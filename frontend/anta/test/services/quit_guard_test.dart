import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/core/mac_layout.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/quit_guard.dart';

/// The order a quit asks the open forms in, and what holds it. What a form
/// answers is `test/widgets/form_sheet_quit_test.dart`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(MacWindow.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// The window's calls and the forms' asks, in one order.
  final log = <String>[];

  setUp(() {
    log.clear();
    MacLayout.debugActive = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      log.add(call.method);
      return null;
    });
  });
  tearDown(() {
    MacLayout.debugActive = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  VoidCallback form(
    QuitGuard quit,
    String name, {
    bool clean = false,
    FutureOr<bool> Function()? ask,
  }) => quit.register(
    isClean: () => clean,
    ask: () async {
      log.add(name);
      return ask == null ? true : ask();
    },
  );

  test('with no form, or none but clean ones, it passes and the window is '
      'left alone', () async {
    final quit = QuitGuard();
    expect(await quit.mayQuit(), isTrue);
    form(quit, 'clean', clean: true);
    expect(await quit.mayQuit(), isTrue);
    expect(log, isEmpty);
  });

  test('the newest is asked first, each behind a window that shows, and the '
      'first that stays ends it', () async {
    final quit = QuitGuard();
    var older = false;
    form(quit, 'oldest');
    form(quit, 'older', ask: () => older);
    form(quit, 'newest');

    expect(await quit.mayQuit(), isFalse);
    expect(log, ['show', 'newest', 'show', 'older']);

    log.clear();
    older = true;
    expect(await quit.mayQuit(), isTrue);
    expect(log.where((call) => call != 'show'), ['newest', 'older', 'oldest']);
  });

  test('a form that goes while another is asked is not asked', () async {
    final quit = QuitGuard();
    final leave = form(quit, 'gone');
    form(
      quit,
      'asked',
      ask: () {
        leave();
        leave();
        return true;
      },
    );

    expect(await quit.mayQuit(), isTrue);
    expect(log, ['show', 'asked']);
  });

  test('a second quit under the question is refused and shows it again, and '
      'the first still has its answer', () async {
    final quit = QuitGuard();
    final answer = Completer<bool>();
    form(quit, 'form', ask: () => answer.future);

    final first = quit.mayQuit();
    await pumpEventQueue();
    expect(await quit.mayQuit(), isFalse);
    expect(log, ['show', 'form', 'show']);

    answer.complete(true);
    expect(await first, isTrue);
  });

  test('a form that throws stays, is reported, and is asked again by the next '
      'quit', () async {
    final reported = <Object>[];
    final report = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = report);
    final quit = QuitGuard();
    form(quit, 'form', ask: () => throw StateError('form'));

    expect(await quit.mayQuit(), isFalse);
    expect(await quit.mayQuit(), isFalse);
    expect(reported, [isStateError, isStateError]);
    expect(log, ['show', 'form', 'show', 'form']);
  });

  test('off the Mac layout nothing is registered', () async {
    MacLayout.debugActive = false;
    final quit = QuitGuard();
    form(quit, 'form', ask: () => false)();
    form(quit, 'form', ask: () => false);

    expect(quit.isEmpty, isTrue);
    expect(await quit.mayQuit(), isTrue);
    expect(log, isEmpty);
  });
}
