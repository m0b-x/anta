import 'dart:async';
import 'dart:io';

import 'package:anta/constants/app_constants.dart';
import 'package:anta/core/mac_layout.dart';
import 'package:anta/services/mac_window.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/qa/src/agent_protocol.dart';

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

  test('a close from the menu, the system\'s titles and the checks reach the '
      'window', () async {
    final heard = <String, Object?>{};
    messenger.setMockMethodCallHandler(channel, (call) async {
      heard[call.method] = call.arguments;
      return null;
    });
    final mac = MacWindow();
    await mac.closeWindow();
    await mac.nameSystemItems(
      {'hide:': 'ANTA ausblenden', 'toggleFullScreen:': 'Vollbildmodus'},
      inFullScreen: {'toggleFullScreen:': 'Vollbildmodus aus'},
    );
    await mac.checkMenuItems([
      ['View', 'Month'],
    ]);
    expect(heard, {
      MacWindow.closeWindowMethod: null,
      MacWindow.systemTitlesMethod: {
        'titles': {
          'hide:': 'ANTA ausblenden',
          'toggleFullScreen:': 'Vollbildmodus',
        },
        'inFullScreen': {'toggleFullScreen:': 'Vollbildmodus aus'},
      },
      MacWindow.checkMenuItemsMethod: [
        ['View', 'Month'],
      ],
    });
  });

  group('while a quit is answered', () {
    final told = <Object?>[];
    setUp(() {
      told.clear();
      MacLayout.debugActive = true;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == MacWindow.answeringQuitMethod) {
          told.add(call.arguments);
        }
        return null;
      });
    });
    tearDown(() => MacLayout.debugActive = null);

    test('the window is told, and has heard the end of it first', () async {
      final answer = Completer<String>();
      final heardEnd = Completer<void>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        told.add(call.arguments);
        if (call.arguments == false) await heardEnd.future;
        return null;
      });
      String? answered;
      unawaited(
        MacWindow()
            .whileAnsweringQuit(() => answer.future)
            .then((value) => answered = value),
      );
      await pumpEventQueue();
      expect(told, [true]);

      answer.complete('exit');
      await pumpEventQueue();
      expect(told, [true, false]);
      expect(answered, isNull);

      heardEnd.complete();
      await pumpEventQueue();
      expect(answered, 'exit');
    });

    test('an answer that throws ends it too', () async {
      await expectLater(
        MacWindow().whileAnsweringQuit<void>(() => throw StateError('flush')),
        throwsStateError,
      );
      expect(told, [true, false]);
    });

    test('a second one that slipped in ends nothing for the first', () async {
      final mac = MacWindow();
      final first = Completer<void>();
      final waiting = mac.whileAnsweringQuit(() => first.future);
      await mac.whileAnsweringQuit(() async {});
      expect(told, [true]);

      first.complete();
      await waiting;
      expect(told, [true, false]);
    });

    test('off the Mac layout it is told nothing', () async {
      MacLayout.debugActive = false;
      expect(await MacWindow().whileAnsweringQuit(() async => 1), 1);
      expect(told, isEmpty);
    });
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
    final delegate = File('macos/Runner/AppDelegate.swift').readAsStringSync();

    /// The method or property of [source] that [signature] opens, to the brace
    /// that closes it at the same indent.
    String body(String source, String signature) {
      final found = RegExp(
        '^( *)[^\\n]*${RegExp.escape(signature)}[\\s\\S]*?^\\1\\}\$',
        multiLine: true,
      ).stringMatch(source);
      expect(found, isNotNull, reason: signature);
      return found!;
    }

    test('speaks the same channel', () {
      expect(swift, contains('name: "${MacWindow.channelName}"'));
      for (final method in [
        MacWindow.showMethod,
        MacWindow.bringBackMethod,
        MacWindow.leadingInsetMethod,
        MacWindow.titleBarPressedMethod,
        MacWindow.answeringQuitMethod,
        MacWindow.closeWindowMethod,
        MacWindow.systemTitlesMethod,
        MacWindow.checkMenuItemsMethod,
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

    test('ends an Escape nobody wanted in either layout, and passes every '
        'other key on', () {
      final keyDown = body(swift, 'func keyDown(with event: NSEvent)');
      expect(keyDown, contains('guard !cancels else'));
      expect(keyDown, contains('super.keyDown(with: event)'));
    });

    test('gives Flutter the keys only when nobody has them', () {
      expect(
        body(swift, 'func windowDidBecomeKey('),
        contains('giveFlutterTheKeys()'),
      );
      expect(
        body(swift, 'func giveFlutterTheKeys()'),
        contains(
          'guard !Self.phoneLayout, '
          'firstResponder == nil || firstResponder === self',
        ),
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

    test('opens at 1280 × 800, is never under 700 × 480, and remembers its '
        'frame under the name it always had', () {
      expect(
        swift,
        contains('firstContentSize = NSSize(width: 1280, height: 800)'),
      );
      expect(
        swift,
        contains('smallestContentSize = NSSize(width: 700, height: 480)'),
      );
      expect(swift, contains('frameName = "MainFlutterWindow"'));
      final placed = body(swift, 'func placeForLaunch()');
      expect(placed, contains('contentMinSize = Self.smallestContentSize'));
      expect(placed, contains('setFrameUsingName(Self.frameName)'));
      expect(placed, contains('setFrameAutosaveName(Self.frameName)'));
    });

    test('leaves the phone layout the stock window, whose close ends the '
        'app', () {
      expect(
        body(swift, 'override func awakeFromNib()'),
        matches(
          RegExp(
            r'if !Self\.phoneLayout \{\s*takeTitleBar\(\)\s*'
            r'placeForLaunch\(\)\s*\}',
          ),
        ),
      );
      // The delegate's notifications reach the Mac layout's window alone.
      expect('delegate = self'.allMatches(swift), hasLength(1));
      expect(body(swift, 'func takeTitleBar()'), contains('delegate = self'));

      expect(
        body(swift, 'func windowShouldClose('),
        matches(
          RegExp(
            r'-> Bool \{\s*guard !Self\.phoneLayout else \{ return true \}',
          ),
        ),
      );
      expect(
        body(swift, 'override func sendEvent('),
        contains('if !Self.phoneLayout, event.type == .leftMouseDown'),
      );
      expect(
        body(swift, 'var buttonsEnd: CGFloat'),
        contains('guard !Self.phoneLayout,'),
      );
      expect(
        body(delegate, 'func applicationShouldHandleReopen('),
        contains('guard !MainFlutterWindow.phoneLayout,'),
      );
    });

    test('makes a Control-click of the Mac layout, in the content alone, the '
        'right button\'s from its press to its release', () {
      final release = swift.replaceAll(
        RegExp(r'^ *#if DEBUG$[\s\S]*?^ *#endif$', multiLine: true),
        '',
      );
      // Decided at the press alone, so nothing held later changes one.
      expect('pressIsSecondary = '.allMatches(release), hasLength(2));
      expect(release, contains('private var pressIsSecondary = false'));
      expect(
        body(release, 'override func sendEvent('),
        matches(
          RegExp(
            r'if event\.type == \.leftMouseDown \{ '
            r'pressIsSecondary = isControlClick\(event\) \}\s*'
            r'if pressIsSecondary, let secondary = secondary\(event\) \{\s*'
            r'super\.sendEvent\(secondary\)\s*return\s*\}',
          ),
        ),
      );
      expect(
        body(release, 'func isControlClick('),
        allOf(
          contains(
            'guard !Self.phoneLayout, press.modifierFlags.contains(.control),',
          ),
          contains('return hit.isDescendant(of: content)'),
        ),
      );
      expect(
        body(release, 'func secondary('),
        allOf([
          contains('case .leftMouseDown: type = .rightMouseDown'),
          contains('case .leftMouseDragged: type = .rightMouseDragged'),
          contains('case .leftMouseUp: type = .rightMouseUp'),
          contains('default: return nil'),
          contains('modifierFlags: event.modifierFlags'),
        ]),
      );
    });

    test('does not end with its last window on the Mac layout, and a Dock '
        'click brings the window back or calls its hide off', () {
      expect(
        body(delegate, 'func applicationShouldTerminateAfterLastWindowClosed('),
        contains('return MainFlutterWindow.phoneLayout'),
      );
      final reopen = body(delegate, 'func applicationShouldHandleReopen(');
      expect(reopen, contains('!flag || window.isHiding'));
      expect(reopen, contains('window.reveal()'));
      expect(
        body(swift, 'func reveal()'),
        allOf(
          contains('pendingHide = nil'),
          contains('hidesAfterFullScreen = false'),
          contains('NSApp.unhide(nil)'),
        ),
      );
    });

    test('closes from the menu by the red button\'s own way, and never by '
        'performClose:, which beeps', () {
      expect(
        swift,
        matches(
          RegExp(
            r'case "closeWindow":\s*//[^\n]*\s*'
            r'_ = windowShouldClose\(self\)\s*result\(nil\)',
          ),
        ),
      );
      final release = swift.replaceAll(
        RegExp(r'^ *#if DEBUG$[\s\S]*?^ *#endif$', multiLine: true),
        '',
      );
      expect(release, isNot(contains('performClose(')));
    });

    test('titles the system\'s items in the xib\'s menu, taken before Flutter '
        'can replace it, and checks items in the menu that shows', () {
      final awake = body(swift, 'override func awakeFromNib()');
      final taken = awake.indexOf('systemMenu = NSApp.mainMenu');
      expect(taken, isPositive);
      expect(taken, lessThan(awake.indexOf('FlutterViewController()')));

      expect(
        body(swift, 'func nameSystemItems('),
        allOf(
          contains('titles[NSStringFromSelector(action)]'),
          contains('name(systemMenu)'),
          contains('name(NSApp.mainMenu)'),
          contains('styleMask.contains(.fullScreen)'),
        ),
      );
      expect(body(swift, 'func handle('), contains('named["titles"]'));
      expect(body(swift, 'func handle('), contains('named["inFullScreen"]'));
      for (final turn in ['Enter', 'Exit']) {
        expect(
          body(swift, 'func windowDid${turn}FullScreen('),
          contains('nameSystemItems()'),
        );
      }
      expect(
        body(swift, 'func checkMenuItems('),
        allOf(
          contains('var menu = NSApp.mainMenu'),
          contains('found?.state = .on'),
        ),
      );
    });

    test('refuses a quit while Dart answers one, and hands every other on', () {
      expect(
        body(swift, 'func handle('),
        contains('isAnsweringQuit = call.arguments as? Bool ?? false'),
      );
      expect(
        body(delegate, 'func applicationShouldTerminate('),
        matches(
          RegExp(
            r'window\.isAnsweringQuit\s*'
            r'else \{ return super\.applicationShouldTerminate\(sender\) \}\s*'
            r'window\.reveal\(\)\s*return \.terminateCancel',
          ),
        ),
      );
    });

    test('hides at once while Dart is not there to answer', () {
      expect(
        body(swift, 'func windowShouldClose('),
        matches(RegExp(r'guard dartAttached else \{\s*hide\(\)')),
      );
      expect(body(swift, 'func handle('), contains('dartAttached = true'));
    });

    test('drops a hide that waited for a full screen it could not leave', () {
      expect(
        body(swift, 'func windowDidFailToExitFullScreen('),
        allOf(
          contains('hidesAfterFullScreen = false'),
          contains('toolbar?.isVisible = false'),
        ),
      );
    });

    test('defines DEBUG in the Debug configuration alone', () {
      final project = File(
        'macos/Runner.xcodeproj/project.pbxproj',
      ).readAsStringSync();
      final configurations = RegExp(
        r'isa = XCBuildConfiguration;[\s\S]*?\bname = (\w+);',
      ).allMatches(project);
      expect(
        {for (final found in configurations) found.group(1)},
        {'Debug', 'Profile', 'Release'},
      );
      expect(
        {
          for (final found in configurations)
            if (RegExp(
              r'SWIFT_ACTIVE_COMPILATION_CONDITIONS = [^;]*\bDEBUG\b|-D ?DEBUG',
            ).hasMatch(found.group(0)!))
              found.group(1),
        },
        {'Debug'},
      );
      for (final config in Directory('macos/Runner/Configs').listSync()) {
        expect(
          (config as File).readAsStringSync(),
          isNot(contains('SWIFT_ACTIVE_COMPILATION_CONDITIONS')),
          reason: config.path,
        );
      }
    });

    test("holds in the probe's tables the keys the harness offers, each at a "
        'place of its own', () {
      final tables = [
        for (final table in ['namedKeys', 'letterCodes'])
          RegExp(
            '$table: [^=]*= \\[([\\s\\S]*?)\\n  \\]',
          ).firstMatch(swift)![1]!,
      ];
      final codes = <String, String>{
        for (final entry in RegExp(
          r'"(\w+)": \("[^"]+", (\d+)\)',
        ).allMatches(tables.first))
          entry[1]!: entry[2]!,
        for (final entry in RegExp(
          r'"([a-z0-9,.=\[\]-])": (\d+)',
        ).allMatches(tables.last))
          entry[1]!: entry[2]!,
      };
      expect(codes.keys, unorderedEquals(agentWindowKeys));
      expect(codes.values.toSet(), hasLength(codes.length));
    });

    test('refuses what the probe could only pretend to do', () {
      final probe = body(swift, 'func probe(');
      String part(String from, String to) => probe.substring(
        probe.indexOf('case "$from":'),
        probe.indexOf('case "$to":'),
      );
      expect(
        part('probeClick', 'probeKey'),
        contains('guard isVisible else { return refuse(result, "device"'),
      );
      final key = part('probeKey', 'probeSize');
      expect(
        key,
        contains(
          'guard let stroke = Self.stroke(key) else {\n'
          '        return refuse(result, "usage"',
        ),
      );
      expect(
        key,
        contains('guard isKeyWindow || modifiers.contains("metaLeft") else'),
      );
      final size = part('probeSize', 'probeClose');
      expect(size, contains('else { return refuse(result, "usage"'));
      expect(size, contains('guard !styleMask.contains(.fullScreen) else'));
      expect(swift, contains('"${AgentKeys.isKey}": isKeyWindow,'));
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
  test('launch attaches the window on the Mac layout alone, before anything '
      'is drawn, and a close writes what is unsaved once there is a registry '
      'to ask', () {
    final source = File('lib/main.dart').readAsStringSync();
    final attaches = source.indexOf(
      RegExp(
        r'if \(MacLayout\.active\) \{\s*'
        r'await MacWindow\.instance\.attach\(onClose: _writeUnsaved\);',
      ),
    );
    expect(attaches, greaterThan(source.indexOf('void main() async {')));
    expect(attaches, greaterThan(source.indexOf('MacLayout.resolve(')));
    expect(attaches, lessThan(source.indexOf('await openDatabaseForLaunch(')));
    expect('MacWindow.instance'.allMatches(source), hasLength(1));

    expect(
      source,
      matches(
        RegExp(
          r'Future<void> _writeUnsaved\(\) async \{\s*'
          r'if \(!getIt\.isRegistered<UnsavedWorkRegistry>\(\)\) return;\s*'
          r'await getIt<UnsavedWorkRegistry>\(\)\.flushAll\(\);',
        ),
      ),
    );
  });
}
