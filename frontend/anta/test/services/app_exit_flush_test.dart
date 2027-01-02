import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:anta/constants/app_constants.dart';
import 'package:anta/core/mac_layout.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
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

  group('beside the platform', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel(MacWindow.channelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];

    setUp(() {
      calls.clear();
      for (final heard in [channel, SystemChannels.platform]) {
        messenger.setMockMethodCallHandler(heard, (call) async {
          calls.add('${call.method} ${call.arguments}');
          return null;
        });
      }
    });
    tearDown(() {
      MacLayout.debugActive = null;
      for (final heard in [channel, SystemChannels.platform]) {
        messenger.setMockMethodCallHandler(heard, null);
      }
    });

    test("the Mac's window is told of the question and the flush, and that "
        'both are over before the answer', () async {
      MacLayout.debugActive = true;
      Future<AppExitResponse> request(bool yes) => answerExitRequest(
        window: MacWindow(),
        mayQuit: () async {
          calls.add('ask');
          return yes;
        },
        flush: () async {
          calls.add('flush');
          return AppExitResponse.exit;
        },
      );

      expect(await request(true), AppExitResponse.exit);
      expect(calls, [
        'answeringQuit true',
        'ask',
        'flush',
        'answeringQuit false',
      ]);

      calls.clear();
      expect(await request(false), AppExitResponse.cancel);
      expect(calls, ['answeringQuit true', 'ask', 'answeringQuit false']);
    });

    test('off the Mac layout no window hears of an exit request', () async {
      MacLayout.debugActive = false;
      await answerExitRequest(
        mayQuit: () async => true,
        flush: () async => AppExitResponse.exit,
      );
      expect(calls, isEmpty);
    });

    test('a forced exit passes a dirty form on the Mac, and off it is the '
        "platform's alone", () async {
      for (final mac in [true, false]) {
        MacLayout.debugActive = true;
        final guard = QuitGuard(window: MacWindow())
          ..register(
            isGone: () => false,
            isClean: () => false,
            isFrontmost: () => false,
            close: () {},
            ask: () async => false,
          );
        MacLayout.debugActive = mac;
        calls.clear();
        await forceAppExit(guard: guard);
        expect(calls, ['SystemNavigator.pop null']);
        expect(await guard.mayQuit(), mac);
      }
    });

    /// Quits over an owner whose flush stores what it holds or, for as long as
    /// it [fails], does not; and says how often the user was asked.
    Future<(AppExitResponse, int)> quit({
      required bool fails,
      bool mac = true,
      bool yes = false,
      QuitGuard? guard,
    }) async {
      MacLayout.debugActive = mac;
      var written = false;
      var asked = 0;
      final answer = await flushBeforeAppExit(
        unsavedWork: UnsavedWorkRegistry()
          ..registerHolder(
            () async => fails ? throw StateError('disk full') : written = true,
            isWritten: () => written,
          ),
        afterwards: const [],
        guard: guard ?? QuitGuard(window: MacWindow()),
        quitAnyway: () async {
          asked++;
          return yes;
        },
      );
      return (answer, asked);
    }

    test('a quit of the Mac app that could not store everything asks once, '
        'and does as it is told', () async {
      expect(await quit(fails: true), (AppExitResponse.cancel, 1));
      expect(await quit(fails: true, yes: true), (AppExitResponse.exit, 1));
    });

    test('one that stored everything asks nothing', () async {
      expect(await quit(fails: false), (AppExitResponse.exit, 0));
      expect(calls, isEmpty);
    });

    test('an exit off the Mac layout, and a forced one, ask nothing whatever '
        'was stored', () async {
      expect(await quit(fails: true, mac: false), (AppExitResponse.exit, 0));
      final forced = QuitGuard(window: MacWindow())..force();
      expect(await quit(fails: true, guard: forced), (AppExitResponse.exit, 0));
    });

    test('nothing in the app ends it past the helper', () {
      final past = [
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              file.readAsStringSync().contains('=> SystemNavigator.pop'))
            file.path,
      ];
      expect(past, isEmpty);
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
    expect(method, contains('AppDialogs.confirmQuitAnyway(context)'));
    expect(method, contains('getIt<UnsavedWorkRegistry>()'));
    expect(method, contains('CounterService.instanceOrNull?.flush()'));
    expect(method, contains('getIt<NavigationHistoryService>().flush'));
  });
}
