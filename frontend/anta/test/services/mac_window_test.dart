import 'dart:async';
import 'dart:io';

import 'package:anta/constants/app_constants.dart';
import 'package:anta/core/mac_layout.dart';
import 'package:anta/services/mac_window.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(MacWindow.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final calls = <String>[];

  /// The window's end of the channel, with [inset] as its buttons' end.
  void window({double inset = 79}) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == MacWindow.leadingInsetMethod ? inset : null;
    });
  }

  /// A call from the window; completes with Dart's answer.
  Future<ByteData?> fromWindow(String method, [Object? arguments]) {
    final answer = Completer<ByteData?>();
    unawaited(
      messenger.handlePlatformMessage(
        MacWindow.channelName,
        channel.codec.encodeMethodCall(MethodCall(method, arguments)),
        answer.complete,
      ),
    );
    return answer.future;
  }

  setUp(calls.clear);
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    channel.setMethodCallHandler(null);
  });

  group('the leading inset', () {
    test('is zero until attached, then what the window answers', () async {
      window();
      final mac = MacWindow();
      expect(mac.leadingInset.value, 0);

      await mac.attach(onClose: () async {});
      expect(mac.leadingInset.value, 79);
    });

    test('follows the window into full screen and back', () async {
      window();
      final mac = MacWindow();
      await mac.attach(onClose: () async {});
      final seen = <double>[];
      mac.leadingInset.addListener(() => seen.add(mac.leadingInset.value));

      await fromWindow(MacWindow.leadingInsetChangedMethod, 0.0);
      await fromWindow(MacWindow.leadingInsetChangedMethod, 79.0);
      expect(seen, [0, 79]);
    });
  });

  group('a close', () {
    test('is answered only once the unsaved work is written', () async {
      window();
      final written = Completer<void>();
      await MacWindow().attach(onClose: () => written.future);

      var answered = false;
      final answer = fromWindow(MacWindow.closeMethod)
        ..then((_) => answered = true);
      await pumpEventQueue();
      expect(answered, isFalse);

      written.complete();
      await answer;
      expect(answered, isTrue);
    });

    test('is answered when the write throws too', () async {
      window();
      await MacWindow().attach(onClose: () async => throw StateError('full'));

      expect(await fromWindow(MacWindow.closeMethod), isNotNull);
    });
  });

  test('show and a title bar press reach the window', () async {
    window();
    final mac = MacWindow();
    await mac.show();
    mac.titleBarPressed();
    await pumpEventQueue();
    expect(calls, [MacWindow.showMethod, MacWindow.titleBarPressedMethod]);
  });

  test('a runner without the channel costs nothing', () async {
    final mac = MacWindow();
    await mac.attach(onClose: () async {});
    await mac.show();
    mac.titleBarPressed();
    await pumpEventQueue();
    expect(mac.leadingInset.value, 0);
  });

  // The runner has no test target in the gate, so what both sides must agree
  // on is pinned as text.
  group('the runner', () {
    final swift = File(
      'macos/Runner/MainFlutterWindow.swift',
    ).readAsStringSync();

    test('speaks the same channel', () {
      expect(swift, contains('name: "${MacWindow.channelName}"'));
      for (final method in [
        MacWindow.showMethod,
        MacWindow.leadingInsetMethod,
        MacWindow.titleBarPressedMethod,
      ]) {
        expect(swift, contains('case "$method":'));
      }
      for (final method in [
        MacWindow.closeMethod,
        MacWindow.leadingInsetChangedMethod,
      ]) {
        expect(swift, contains('invokeMethod("$method"'));
      }
    });

    test('reads the phone-layout switch by the same rule', () {
      expect(
        swift,
        contains('environment["${MacLayout.phoneLayoutVariable}"] == "1"'),
      );
    });

    test('waits for a close longer than a write may take', () {
      final patience = RegExp(
        r'closePatience: TimeInterval = (\d+)',
      ).firstMatch(swift)!.group(1)!;
      expect(
        Duration(seconds: int.parse(patience)),
        greaterThan(AppConstants.unsavedWorkFlushLimit),
      );
    });

    test('keeps the probe out of a release build', () {
      final release = swift.replaceAll(
        RegExp(r'^ *#if DEBUG$[\s\S]*?^ *#endif$', multiLine: true),
        '',
      );
      expect(swift, contains('_lastDragRegionData'));
      expect(release, isNot(contains('_lastDragRegionData')));
      expect(release, isNot(contains('probe')));
    });
  });

  // No test pumps the app root, so its wiring is pinned as text, as in
  // `app_exit_flush_test.dart`.
  test('the app root attaches the window on the Mac layout alone, and a close '
      'writes what is unsaved', () {
    final attach = RegExp(
      r'if \(MacLayout\.active\) \{[\s\S]*?^    \}',
      multiLine: true,
    ).stringMatch(File('lib/main.dart').readAsStringSync());

    expect(attach, contains('MacWindow.instance.attach('));
    expect(attach, contains('getIt<UnsavedWorkRegistry>().flushAll'));
  });
}
