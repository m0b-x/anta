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

  /// The window's calls, the system's sounds and the forms' asks, in one
  /// order.
  final log = <String>[];
  const alert = 'SystemSoundType.alert';

  setUp(() {
    log.clear();
    MacLayout.debugActive = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      log.add(call.method);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      log.add('${call.arguments}');
      return null;
    });
  });
  tearDown(() {
    MacLayout.debugActive = null;
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  VoidCallback form(
    QuitGuard quit,
    String name, {
    bool clean = false,
    bool gone = false,
    bool Function()? isFrontmost,
    VoidCallback? close,
    FutureOr<bool> Function()? ask,
  }) => quit.register(
    isGone: () => gone,
    isClean: () => clean,
    isFrontmost: isFrontmost ?? () => true,
    close: () {
      log.add('close $name');
      close?.call();
    },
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

  test('a small window is settled before the form under it is asked, and not '
      'once it has gone', () async {
    final quit = QuitGuard();
    form(quit, 'form');
    late final VoidCallback release;
    release = quit.registerDraft(() async {
      log.add('draft');
      release();
      return true;
    });

    expect(await quit.mayQuit(), isTrue);
    expect(log, ['draft', 'show', 'form']);

    log.clear();
    expect(await quit.mayQuit(), isTrue);
    expect(log, ['show', 'form']);
  });

  test('a form over a small window goes first: a touched one is asked, a clean '
      'one in its way closes', () async {
    final quit = QuitGuard();
    form(quit, 'under');
    late final VoidCallback release;
    release = quit.registerDraft(() async {
      log.add('draft');
      if (!log.contains('close clean')) return false;
      release();
      return true;
    });
    late final VoidCallback close;
    close = form(quit, 'clean', clean: true, close: () => close());
    final leave = form(quit, 'over', ask: () => false);

    expect(await quit.mayQuit(), isFalse);
    expect(log, ['show', 'over']);

    log.clear();
    leave();
    expect(await quit.mayQuit(), isTrue);
    expect(log, ['draft', 'show', 'close clean', 'draft', 'show', 'under']);
  });

  test('one that stays holds the quit, and one that throws holds only the '
      'first', () async {
    final quit = QuitGuard();
    form(quit, 'form');
    final release = quit.registerDraft(() async => false);
    expect(await quit.mayQuit(), isFalse);
    expect(log, ['show', alert]);

    release();
    quit.registerDraft(() async => throw StateError('broken'));
    final reported = <Object>[];
    final onError = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = onError);
    expect(await quit.mayQuit(), isFalse);
    expect(reported, [isA<StateError>()]);
    expect(await quit.mayQuit(), isTrue);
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
    expect(log, ['show', 'form', 'show', alert]);

    answer.complete(true);
    expect(await first, isTrue);
  });

  test('a form that is gone passes, and flashes no window', () async {
    final quit = QuitGuard();
    form(quit, 'leaving', gone: true);
    expect(await quit.mayQuit(), isTrue);
    expect(log, isEmpty);
  });

  test('clean forms in front of a dirty one close, the topmost first, and it '
      'is asked', () async {
    final quit = QuitGuard();
    final stack = ['dirty', 'lower', 'upper'];
    bool Function() onTop(String name) =>
        () => stack.last == name;
    form(quit, 'dirty', isFrontmost: onTop('dirty'));
    for (final name in ['lower', 'upper']) {
      form(
        quit,
        name,
        clean: true,
        isFrontmost: onTop(name),
        close: stack.removeLast,
      );
    }

    expect(await quit.mayQuit(), isTrue);
    expect(log, ['show', 'close upper', 'close lower', 'dirty']);
  });

  test('under anything else a dirty form is not asked: the window comes and '
      'the alert sounds', () async {
    final quit = QuitGuard();
    form(quit, 'dirty', isFrontmost: () => false);
    form(quit, 'clean', clean: true, isFrontmost: () => false);

    expect(await quit.mayQuit(), isFalse);
    expect(log, ['show', alert]);
  });

  test('a form that throws stays, is reported, and is passed by from then on, '
      'while the others are still asked', () async {
    final reported = <Object>[];
    final report = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = report);
    final quit = QuitGuard();
    var stays = true;
    form(quit, 'other', ask: () => !stays);
    form(quit, 'broken', ask: () => throw StateError('ask'));
    quit.register(
      isGone: () => false,
      isClean: () => throw StateError('isClean'),
      isFrontmost: () => true,
      close: () {},
      ask: () async => false,
    );

    expect(await quit.mayQuit(), isFalse);
    expect(await quit.mayQuit(), isFalse);
    expect(reported, [isStateError, isStateError]);
    expect(log, ['show', 'broken']);

    log.clear();
    expect(await quit.mayQuit(), isFalse);
    expect(log, ['show', 'other']);
    stays = false;
    expect(await quit.mayQuit(), isTrue);
    expect(reported, hasLength(2));
  });

  test('a forced quit passes a dirty form, asked already or not', () async {
    final quit = QuitGuard();
    form(quit, 'form', ask: () => Completer<bool>().future);
    final waiting = quit.mayQuit();
    await pumpEventQueue();

    quit
      ..force()
      ..force();
    expect(await waiting, isTrue);
    log.clear();
    expect(await quit.mayQuit(), isTrue);
    expect(log, isEmpty);
  });

  test('a question of its own is put behind a window that shows, not raised '
      'twice, and passed by a forced quit', () async {
    final quit = QuitGuard();
    var asked = 0;
    final first = quit.ask(() {
      asked++;
      return Completer<bool>().future;
    });
    await pumpEventQueue();
    expect(log, ['show']);

    expect(await quit.ask(() async => true), isFalse);
    expect(await quit.mayQuit(), isFalse);
    expect(log, ['show', 'show', alert, 'show', alert]);
    expect(asked, 1);

    quit.force();
    expect(await first, isTrue);
  });

  test('a question of its own has its answer passed on', () async {
    final quit = QuitGuard();
    for (final yes in [false, true]) {
      expect(await quit.ask(() async => yes), yes);
    }
  });

  test('a question of its own that throws lets the quit through, is reported, '
      'and leaves room for the next', () async {
    final reported = <Object>[];
    final report = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = report);
    final quit = QuitGuard();

    expect(await quit.ask(() async => throw StateError('no window')), isTrue);
    expect(await quit.ask(() => throw StateError('no window')), isTrue);
    expect(reported, [isStateError, isStateError]);
    expect(await quit.ask(() async => false), isFalse);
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
