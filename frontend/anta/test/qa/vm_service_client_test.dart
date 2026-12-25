import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/qa/qa.dart'
    show
        InstalledLaunch,
        LaunchCommand,
        QaCommand,
        QaCommandRunner,
        QaContext,
        QaMarkers;
import '../../tool/qa/src/agent_client.dart';
import '../../tool/qa/src/agent_protocol.dart';
import '../../tool/qa/src/cancel.dart';
import '../../tool/qa/src/device.dart';
import '../../tool/qa/src/device_select.dart';
import '../../tool/qa/src/errors.dart';
import '../../tool/qa/src/paths.dart';
import '../../tool/qa/src/vm_service_client.dart';

/// A stand-in VM service: answers `getVM`, `getIsolate` and the driver
/// extension the way the real one does, so the client's framing and isolate
/// discovery are exercised end to end over a real WebSocket.
class _FakeVmService {
  _FakeVmService(this.server) {
    server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      sockets.add(socket);
      socket.listen(
        (data) => _handle(socket, jsonDecode(data as String) as Map),
      );
    });
  }

  static Future<_FakeVmService> start() async =>
      _FakeVmService(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer server;
  final List<WebSocket> sockets = [];
  final List<Map<String, dynamic>> requests = [];
  final Map<String, String> agentReplies = {};

  /// The op the app ends on instead of answering it.
  String? diesOn;

  String get httpUri => 'http://127.0.0.1:${server.port}/token=/';

  void _handle(WebSocket socket, Map request) {
    requests.add(Map<String, dynamic>.from(request));
    final id = request['id'];
    final method = request['method'];
    final params = (request['params'] as Map?) ?? const {};
    Object? result;
    Map<String, Object?>? error;
    switch (method) {
      case 'getVM':
        result = {
          'type': 'VM',
          'isolates': [
            {'id': 'isolates/drift', 'name': 'Drift isolate worker'},
            {'id': 'isolates/main', 'name': 'main'},
          ],
        };
      case 'getIsolate':
        result = params['isolateId'] == 'isolates/main'
            ? {
                'extensionRPCs': [
                  'ext.flutter.inspector.show',
                  driverExtensionMethod,
                ],
              }
            : {'type': 'Sentinel', 'kind': 'Collected'};
      case driverExtensionMethod:
        final message = params['message'] as String? ?? '';
        final op = (jsonDecode(message) as Map)[AgentKeys.op];
        if (op == diesOn) {
          unawaited(socket.close());
          return;
        }
        result = {
          'isError': false,
          'response': {
            'message':
                agentReplies[op] ??
                jsonEncode({
                  AgentKeys.ok: false,
                  AgentKeys.error: 'no script for $op',
                }),
          },
        };
      default:
        error = {
          'code': -32601,
          'message': 'Method not found',
          'data': {'method': method},
        };
    }
    socket.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        if (error != null) 'error': error else 'result': result,
      }),
    );
  }

  Future<void> close() async {
    for (final socket in sockets) {
      await socket.close();
    }
    await server.close(force: true);
  }
}

void main() {
  group('vmServiceWebSocketUri', () {
    test('turns the printed http URI into the ws endpoint', () {
      expect(
        vmServiceWebSocketUri('http://127.0.0.1:61234/abc=/').toString(),
        'ws://127.0.0.1:61234/abc=/ws',
      );
      expect(
        vmServiceWebSocketUri('http://127.0.0.1:54321/').toString(),
        'ws://127.0.0.1:54321/ws',
      );
    });

    test('leaves a ws URI alone and adds a missing /ws', () {
      expect(
        vmServiceWebSocketUri('ws://127.0.0.1:1/x=/ws').toString(),
        'ws://127.0.0.1:1/x=/ws',
      );
      expect(
        vmServiceWebSocketUri('ws://127.0.0.1:1/x=').toString(),
        'ws://127.0.0.1:1/x=/ws',
      );
    });

    test('rejects anything that is not a service URI', () {
      expect(() => vmServiceWebSocketUri(''), throwsA(isA<UsageFailure>()));
      expect(
        () => vmServiceWebSocketUri('ftp://x'),
        throwsA(isA<UsageFailure>()),
      );
    });
  });

  test(
    'vmServiceHttpUri is the shape the engine serves without auth codes',
    () {
      expect(vmServiceHttpUri('127.0.0.1', 5000), 'http://127.0.0.1:5000/');
    },
  );

  test('pickFreePort returns a bindable loopback port', () async {
    final port = await pickFreePort();
    expect(port, greaterThan(0));
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
    await socket.close();
  });

  group('VmServiceClient against a fake service', () {
    late _FakeVmService service;

    setUp(() async {
      service = await _FakeVmService.start();
    });

    tearDown(() => service.close());

    test('finds the isolate that exposes the driver extension', () async {
      final client = await VmServiceClient.connect(service.httpUri);
      expect(await client.driverIsolateId(), 'isolates/main');
      expect(await client.driverIsolateId(), 'isolates/main');
      final isolateLookups = service.requests
          .where((r) => r['method'] == 'getIsolate')
          .length;
      expect(
        isolateLookups,
        2,
        reason: 'the id is cached after the first walk',
      );
      await client.close();
    });

    test(
      'request_data carries the message to the extension and back',
      () async {
        service.agentReplies[AgentOps.info] = jsonEncode({
          AgentKeys.ok: true,
          AgentKeys.platform: 'iOS',
          AgentKeys.dpr: 3.0,
          AgentKeys.width: 1320,
          AgentKeys.height: 2868,
          AgentKeys.lifecycle: 'resumed',
          AgentKeys.semantics: true,
          AgentKeys.qaMode: true,
          AgentKeys.database: 'qa',
          AgentKeys.qaLog: ['reset: cleared preferences and qa.db'],
        });
        final client = await VmServiceClient.connect(service.httpUri);
        final agent = AgentClient(client, appPackage: 'com.alexzamfir.anta');
        final info = await agent.info();
        expect(info.platform, 'iOS');
        expect(info.screen.width, 1320);
        expect(info.screen.density, 480);
        expect(info.qaLogText, '[qa] reset: cleared preferences and qa.db');
        expect(info.describe(), contains('lifecycle=resumed'));
        final driverCall = service.requests.lastWhere(
          (r) => r['method'] == driverExtensionMethod,
        );
        expect((driverCall['params'] as Map)['command'], 'request_data');
        expect((driverCall['params'] as Map)['isolateId'], 'isolates/main');
        await client.close();
      },
    );

    test('an agent error becomes the matching QaException', () async {
      service.agentReplies[AgentOps.type] = jsonEncode({
        AgentKeys.ok: false,
        AgentKeys.error: 'no text field is focused',
        AgentKeys.errorKind: AgentErrorKinds.target,
      });
      service.agentReplies[AgentOps.key] = jsonEncode({
        AgentKeys.ok: false,
        AgentKeys.error: 'unknown key',
        AgentKeys.errorKind: AgentErrorKinds.usage,
      });
      service.agentReplies[AgentOps.tap] = jsonEncode({
        AgentKeys.ok: false,
        AgentKeys.error: 'boom',
        AgentKeys.stack: 'frame 1\nframe 2',
      });
      final client = await VmServiceClient.connect(service.httpUri);
      final agent = AgentClient(client, appPackage: 'x');
      await expectLater(
        () => agent.typeText('a'),
        throwsA(isA<TargetFailure>()),
      );
      await expectLater(() => agent.key('zz'), throwsA(isA<UsageFailure>()));
      await expectLater(
        () => agent.tap(1, 1),
        throwsA(
          isA<DeviceFailure>().having(
            (e) => e.message,
            'message',
            contains('frame 1'),
          ),
        ),
      );
      await client.close();
    });

    test('an app that ends under a request is a lost connection, and a '
        'request after that is an ordinary failure', () async {
      service.diesOn = AgentOps.window;
      final client = await VmServiceClient.connect(service.httpUri);
      final agent = AgentClient(client, appPackage: 'x');
      await expectLater(
        () => agent.op(AgentOps.window),
        throwsA(isA<ConnectionLost>()),
      );
      await expectLater(
        () => agent.op(AgentOps.window),
        throwsA(allOf(isA<DeviceFailure>(), isNot(isA<ConnectionLost>()))),
      );
    });

    test('a JSON-RPC error surfaces as a device failure', () async {
      final client = await VmServiceClient.connect(service.httpUri);
      await expectLater(
        () => client.call('noSuchMethod'),
        throwsA(
          isA<DeviceFailure>().having(
            (e) => e.message,
            'message',
            contains('Method not found'),
          ),
        ),
      );
      await client.close();
    });

    test('connecting to a closed port fails fast with the address', () async {
      final port = await pickFreePort();
      await expectLater(
        () => VmServiceClient.connect('http://127.0.0.1:$port/'),
        throwsA(
          isA<DeviceFailure>().having(
            (e) => e.message,
            'message',
            contains('$port'),
          ),
        ),
      );
    });

    test('waitForVmService gives up when the app is reported gone', () async {
      final port = await pickFreePort();
      await expectLater(
        () => waitForVmService(
          'http://127.0.0.1:$port/',
          timeout: const Duration(seconds: 5),
          interval: const Duration(milliseconds: 10),
          stillWorthWaiting: () async => false,
        ),
        throwsA(
          isA<DeviceFailure>().having(
            (e) => e.message,
            'message',
            contains('exited'),
          ),
        ),
      );
    });

    test(
      'a port that accepts and hangs up reads as not ready, never as a crash',
      () async {
        final forwarder = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        forwarder.listen((socket) => socket.destroy());
        addTearDown(forwarder.close);
        await expectLater(
          () => VmServiceClient.connect('http://127.0.0.1:${forwarder.port}/'),
          throwsA(isA<DeviceFailure>()),
        );
      },
    );

    test(
      'waitForVmService returns a client once the service answers',
      () async {
        final client = await waitForVmService(
          service.httpUri,
          timeout: const Duration(seconds: 5),
        );
        expect(await client.driverIsolateId(), 'isolates/main');
        await client.close();
      },
    );

    group('a closed agent is never handed out', () {
      late Directory root;
      late _NativeDriver native;
      late _LaunchContext ctx;

      setUp(() {
        root = Directory.systemTemp.createTempSync('anta_qa_closed_agent_');
        native = _NativeDriver();
        final globals = QaCommandRunner().argParser.parse([
          '-d',
          'emulator-5556',
        ]);
        ctx = _LaunchContext(
          globals,
          paths: QaPaths(root.path),
          dev: _FailingLaunchDevice(native),
        );
      });

      tearDown(() => root.deleteSync(recursive: true));

      test('driver() resolves again once the cached client closed', () async {
        final vm = await VmServiceClient.connect(service.httpUri);
        final adopted = await ctx.adoptAgent(vm);
        expect(await ctx.driver(), same(adopted));
        await vm.close();
        expect(
          await ctx.driver(),
          same(native),
          reason: 'no VM recorded, so auto falls back to the native layer',
        );
      });

      test(
        'a launch that throws after the force-stop forgets the agent',
        () async {
          final vm = await VmServiceClient.connect(service.httpUri);
          final command = _Launch(vm);
          await expectLater(
            QaCommandRunner(
              contextFactory: (_) => ctx,
              commands: [command],
            ).run(['-d', 'emulator-5556', 'launch-test']),
            throwsA(isA<DeviceFailure>()),
          );
          expect(command.adopted, isNotNull);
          expect(vm.isClosed, isTrue);
          expect(await ctx.driver(), same(native));
        },
      );
    });

    group('launch of an app that is already running', () {
      late Directory root;
      late _NativeDriver native;
      late _RunningAppDevice device;
      late _LaunchContext ctx;

      Future<int?> launch() => QaCommandRunner(
        contextFactory: (_) => ctx,
        commands: [LaunchCommand()],
      ).run(['-d', 'emulator-5558', 'launch']);

      setUp(() {
        root = Directory.systemTemp.createTempSync('anta_qa_relaunched_');
        native = _NativeDriver();
        device = _RunningAppDevice(native, announced: service.httpUri);
        ctx = _LaunchContext(
          QaCommandRunner().argParser.parse(['-d', 'emulator-5558']),
          paths: QaPaths(root.path),
          dev: device,
        );
        service.agentReplies[AgentOps.info] = jsonEncode({
          AgentKeys.ok: true,
          AgentKeys.platform: 'android',
          AgentKeys.lifecycle: 'resumed',
          AgentKeys.qaMode: true,
        });
      });

      tearDown(() => root.deleteSync(recursive: true));

      test('finds the agent of a process the tool did not start', () async {
        // The pass of 2026-11-13: `kill-app`, then scheduled work started
        // the process again. The recorded port is the killed process's (a
        // forward that hangs up), so `auto` had settled on adb.
        final stale = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        stale.listen((socket) => socket.destroy());
        addTearDown(stale.close);
        await ctx.recordUris(vm: 'http://127.0.0.1:${stale.port}/', dtd: null);
        expect(await ctx.driver(), same(native));

        expect(await launch(), 0);

        expect(device.events, ['front', 'discover']);
        expect(await ctx.recordedVmUri(), service.httpUri);
        expect(
          await ctx.driver(),
          isA<AgentClient>(),
          reason: 'the verbs after the launch are back on the agent',
        );
      });

      test('keeps the agent that still answers and reads no log', () async {
        await ctx.recordUris(vm: service.httpUri, dtd: null);
        final before = await ctx.driver();
        expect(before, isA<AgentClient>());

        expect(await launch(), 0);

        expect(device.events, ['front']);
        expect(await ctx.driver(), same(before));
      });
    });
  });

  group('a seedless fresh launch', () {
    late Directory root;
    late _MarkerDevice device;
    late List<String> said;

    Future<int?> runVerb(List<String> args) {
      final ctx = _LaunchContext(
        QaCommandRunner().argParser.parse(['-d', 'emulator-5556']),
        paths: QaPaths(root.path),
        dev: device,
      );
      final runner =
          QaCommandRunner(
              contextFactory: (_) => ctx,
              commands: [_MarkerVerb(), _CancelledLaunch()],
            )
            ..lineSink = (line, {required prefix, required isError}) =>
                said.add(line);
      return runner.run(['-d', 'emulator-5556', ...args]);
    }

    setUp(() {
      root = Directory.systemTemp.createTempSync('anta_qa_markers_');
      device = _MarkerDevice();
      said = [];
    });

    tearDown(() => root.deleteSync(recursive: true));

    test('removes a seed an interrupted reseed left pending', () async {
      device.seedPending = true;
      await runVerb(['markers-test', '--fresh']);
      expect(device.events, ['reset', 'discard seed']);
      expect(said, contains(startsWith('removed a pending qa_seed.json')));
    });

    test('says nothing more when no seed was pending', () async {
      await runVerb(['markers-test', '--fresh']);
      expect(device.events, ['reset', 'discard seed']);
      expect(said, ['qa_reset marker dropped']);
    });

    test('a cancelled launch prints no diagnosis', () async {
      await expectLater(
        runVerb(['cancelled-launch']),
        throwsA(isA<Cancelled>()),
      );
      expect(said.where((l) => l.startsWith('warning')), isEmpty);
    });
  });
}

/// An Android device that records the markers placed on it and whose app
/// never brings its VM service up.
class _MarkerDevice implements Device {
  final List<String> events = [];
  bool seedPending = false;

  @override
  DeviceKind get kind => DeviceKind.android;

  @override
  String get id => 'emulator-5556';

  @override
  String get label => 'Android emulator-5556';

  @override
  String get packageId => 'com.alexzamfir.anta';

  @override
  UiDriver? get nativeDriver => _NativeDriver();

  @override
  Future<bool> isInstalled() async => true;

  @override
  Future<void> dropResetMarker() async => events.add('reset');

  @override
  Future<bool> discardPendingSeed() async {
    events.add('discard seed');
    return seedPending;
  }

  @override
  Future<int?> appPid() async => 4242;

  @override
  Future<AppLaunch> launchApp({
    required int vmServicePort,
    int? previousVmServicePort,
  }) async => const AppLaunch(
    vmServiceUri: 'http://127.0.0.1:1/',
    description: 'scripted',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MarkerVerb extends QaCommand with QaMarkers {
  _MarkerVerb() {
    addMarkerOptions(argParser);
  }

  @override
  String get name => 'markers-test';

  @override
  String get description => 'places the markers asked for';

  @override
  Future<int> run() async {
    await applyMarkers(context, await context.device());
    return 0;
  }
}

/// A launch made under work already cancelled, the way Ctrl+C lands in a
/// pass's reseed.
class _CancelledLaunch extends QaCommand with InstalledLaunch {
  @override
  String get name => 'cancelled-launch';

  @override
  String get description => 'launches under a cancelled token';

  @override
  Future<int> run() async {
    final token = CancelToken()..cancel('interrupted');
    await token.run(() => launchInstalled(context));
    return 0;
  }
}

class _NativeDriver implements UiDriver {
  @override
  Duration get settleAfterAction => Duration.zero;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// An Android device whose launch fails after the force-stop, the way an
/// `am start` that errors does.
class _FailingLaunchDevice implements Device {
  _FailingLaunchDevice(this.native);

  final UiDriver native;

  @override
  DeviceKind get kind => DeviceKind.android;

  @override
  String get id => 'emulator-5556';

  @override
  String get label => 'Android emulator-5556';

  @override
  String get packageId => 'com.alexzamfir.anta';

  @override
  UiDriver? get nativeDriver => native;

  @override
  Future<AppLaunch> launchApp({
    required int vmServicePort,
    int? previousVmServicePort,
  }) => throw DeviceFailure('am start failed');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// An Android device whose app is already running, with its VM service
/// announced in the platform log; a cold launch is never expected.
class _RunningAppDevice implements Device {
  _RunningAppDevice(this.native, {required this.announced});

  final UiDriver native;
  final String announced;
  final List<String> events = [];

  @override
  DeviceKind get kind => DeviceKind.android;

  @override
  String get id => 'emulator-5558';

  @override
  String get label => 'Android emulator-5558';

  @override
  String get packageId => 'com.alexzamfir.anta';

  @override
  UiDriver? get nativeDriver => native;

  @override
  Future<bool> isInstalled() async => true;

  @override
  Future<int?> appPid() async => 10150;

  @override
  Future<void> bringToFront() async => events.add('front');

  @override
  Future<String?> discoverVmServiceUri() async {
    events.add('discover');
    return announced;
  }

  @override
  Future<AppLaunch> launchApp({
    required int vmServicePort,
    int? previousVmServicePort,
  }) => throw StateError('the app is running: no cold launch');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LaunchContext extends QaContext {
  _LaunchContext(
    super.globalResults, {
    required super.paths,
    required this.dev,
  });

  final Device dev;

  @override
  Future<DeviceRef> ref() async =>
      DeviceRef(kind: DeviceKind.android, id: dev.id, label: dev.label);

  @override
  Future<Device> device() async => dev;
}

class _Launch extends QaCommand with InstalledLaunch {
  _Launch(this.vm);

  final VmServiceClient vm;
  AgentClient? adopted;

  @override
  String get name => 'launch-test';

  @override
  String get description => 'adopts an agent, then launches';

  @override
  Future<int> run() async {
    adopted = await context.adoptAgent(vm);
    await launchInstalled(context);
    return 0;
  }
}
