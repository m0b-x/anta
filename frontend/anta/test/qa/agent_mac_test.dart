import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anta/core/mac_layout.dart';
import 'package:anta/core/qa/qa_mode.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/mac_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../test_driver/qa_agent.dart'
    show QaAgent, leaveMarkerFiles, markersRefusal;
import '../../tool/qa/src/agent_protocol.dart';

const _phones = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});
const _everywhere = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
});
const _mac = TargetPlatformVariant({TargetPlatform.macOS});

/// The agent's half of the Mac's levers: what a press is made with on each
/// platform, what a phone refuses, and how the markers are left.
void main() {
  // One for a whole test, as an app has: it keeps the mouse it brought.
  late QaAgent agent;
  setUp(() => agent = QaAgent());

  /// Answers [request] as the driver would hand it over. The agent waits on
  /// the clock and for frames, which only real time brings to an end.
  Future<Map<String, dynamic>> ask(
    WidgetTester tester,
    Map<String, Object?> request,
  ) async {
    final answer = await tester.runAsync(
      () => agent.handle(jsonEncode(request)),
    );
    return jsonDecode(answer!) as Map<String, dynamic>;
  }

  group('a press', () {
    testWidgets('of tap and of drag is a finger on a phone and the mouse on '
        'the Mac', (tester) async {
      final downs = <PointerDeviceKind>[];
      await tester.pumpWidget(
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) => downs.add(event.kind),
          child: const SizedBox.expand(),
        ),
      );
      final tapped = await ask(tester, {
        AgentKeys.op: AgentOps.tap,
        AgentKeys.x: 60,
        AgentKeys.y: 60,
      });
      final dragged = await ask(tester, {
        AgentKeys.op: AgentOps.drag,
        AgentKeys.x: 60,
        AgentKeys.y: 60,
        AgentKeys.x2: 90,
        AgentKeys.y2: 90,
        AgentKeys.holdMs: 0,
        AgentKeys.ms: 50,
      });

      expect(tapped[AgentKeys.ok], isTrue, reason: '$tapped');
      expect(dragged[AgentKeys.ok], isTrue, reason: '$dragged');
      final kind = defaultTargetPlatform == TargetPlatform.macOS
          ? PointerDeviceKind.mouse
          : PointerDeviceKind.touch;
      expect(downs, [kind, kind]);
    }, variant: _everywhere);

    testWidgets('of click has its keys down, and leaves none behind', (
      tester,
    ) async {
      final held = <Set<LogicalKeyboardKey>>[];
      await tester.pumpWidget(
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) =>
              held.add({...HardwareKeyboard.instance.logicalKeysPressed}),
          child: const SizedBox.expand(),
        ),
      );
      final clicked = await ask(tester, {
        AgentKeys.op: AgentOps.click,
        AgentKeys.x: 60,
        AgentKeys.y: 60,
        AgentKeys.modifiers: ['cmd', 'shift'],
      });

      expect(clicked[AgentKeys.ok], isTrue, reason: '$clicked');
      expect(held.single, {
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.shiftLeft,
      });
      expect(HardwareKeyboard.instance.logicalKeysPressed, isEmpty);
    }, variant: _mac);
  });

  testWidgets('a phone refuses every one of them', (tester) async {
    await tester.pumpWidget(const SizedBox.expand());
    for (final op in [
      AgentOps.click,
      AgentOps.hover,
      AgentOps.wheel,
      AgentOps.window,
    ]) {
      final answer = await ask(tester, {
        AgentKeys.op: op,
        AgentKeys.x: 60,
        AgentKeys.y: 60,
      });
      expect(answer[AgentKeys.ok], isFalse, reason: op);
      expect(answer[AgentKeys.errorKind], AgentErrorKinds.usage, reason: op);
      expect(answer[AgentKeys.error], contains('only the Mac'), reason: op);
    }
  }, variant: _phones);

  testWidgets("what the window's probe refuses keeps its words and its "
      'kind', (tester) async {
    const channel = MethodChannel(MacWindow.channelName);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(
        code: AgentErrorKinds.device,
        message: 'a window in full screen has the screen\'s size',
      ),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    await tester.pumpWidget(const SizedBox.expand());
    final answer = await ask(tester, {
      AgentKeys.op: AgentOps.window,
      AgentKeys.action: AgentWindowActions.size,
      AgentKeys.width: 1280,
      AgentKeys.height: 800,
    });
    expect(answer[AgentKeys.errorKind], AgentErrorKinds.device);
    expect(answer[AgentKeys.error], contains('in full screen'));
  }, variant: _mac);

  testWidgets('back goes the road of the menu\'s Back while that is enabled, '
      'and else pops what is in front', (tester) async {
    MacLayout.debugActive = true;
    addTearDown(() => MacLayout.debugActive = null);
    var wentBack = 0;
    var isEnabled = true;
    addTearDown(
      AppCommands.instance.publishBase({
        AppCommandId.goBack: AppCommandBinding(
          invoke: () => wentBack++,
          isEnabled: () => isEnabled,
        ),
      }),
    );
    final navigator = GlobalKey<NavigatorState>();
    PageRoute<void> page(String name) => PageRouteBuilder(
      pageBuilder: (_, _, _) => Text(name, textDirection: TextDirection.ltr),
    );
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navigator,
        color: const Color(0xFF000000),
        onGenerateRoute: (_) => page('home'),
      ),
    );
    unawaited(navigator.currentState!.push(page('over it')));
    await tester.pumpAndSettle();
    const back = {AgentKeys.op: AgentOps.key, AgentKeys.name: 'back'};

    expect((await ask(tester, back))[AgentKeys.popped], isTrue);
    expect(wentBack, 1);
    expect(navigator.currentState!.canPop(), isTrue);

    isEnabled = false;
    expect((await ask(tester, back))[AgentKeys.popped], isTrue);
    expect(wentBack, 1);
    expect(navigator.currentState!.canPop(), isFalse);
  }, variant: _mac);

  group('the markers', () {
    test('are for a QA build that is not on the owner\'s database', () {
      expect(markersRefusal(qaBuild: true, databaseName: 'qa'), isNull);
      expect(
        markersRefusal(qaBuild: false, databaseName: 'qa'),
        contains('not a QA build'),
      );
      for (final name in ['gym_notes', 'GYM_Notes']) {
        expect(
          markersRefusal(qaBuild: true, databaseName: name),
          contains('the owner database'),
          reason: name,
        );
      }
    });

    late Directory temp;
    setUp(() => temp = Directory.systemTemp.createTempSync('anta_qa_marks_'));
    tearDown(() => temp.deleteSync(recursive: true));

    List<String> left() =>
        [for (final entry in temp.listSync()) p.basename(entry.path)]..sort();

    test('are both there, the seed whole, and nothing beside them', () async {
      final answer = await leaveMarkerFiles(
        temp.path,
        reset: true,
        seed: '{"version": 1}',
      );
      expect(left(), [QaMode.resetMarker, QaMode.seedMarker]..sort());
      expect(
        File('${temp.path}/${QaMode.seedMarker}').readAsStringSync(),
        '{"version": 1}',
      );
      expect(answer[AgentKeys.pending], [
        QaMode.resetMarker,
        QaMode.seedMarker,
      ]);
      expect(answer[AgentKeys.discarded], isFalse);
    });

    test('of a seed that cannot be written leave no reset behind, which would '
        'empty the database for nothing', () async {
      // Something in the way of the name the seed is written under.
      Directory('${temp.path}/${QaMode.seedMarker}.part').createSync();
      await expectLater(
        leaveMarkerFiles(temp.path, reset: true, seed: '{}'),
        throwsA(isA<FileSystemException>()),
      );
      expect(left(), ['${QaMode.seedMarker}.part']);
    });

    test('a reset alone drops the seed an earlier run left', () async {
      File('${temp.path}/${QaMode.seedMarker}').writeAsStringSync('{}');
      final answer = await leaveMarkerFiles(temp.path, reset: true, seed: null);
      expect(answer[AgentKeys.discarded], isTrue);
      expect(left(), [QaMode.resetMarker]);
    });
  });
}
