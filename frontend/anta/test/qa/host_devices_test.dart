import 'dart:io';

import 'package:anta/core/mac_layout.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/qa/qa.dart'
    show
        LaunchCommand,
        PhoneLayoutOption,
        QaCommand,
        QaCommandRunner,
        QaContext,
        RelaunchCommand,
        RunAppCommand;
import '../../tool/qa/src/agent_client.dart';
import '../../tool/qa/src/agent_protocol.dart';
import '../../tool/qa/src/device.dart';
import '../../tool/qa/src/errors.dart';
import '../../tool/qa/src/ios_device.dart';
import '../../tool/qa/src/macos_device.dart';
import '../../tool/qa/src/markers.dart';
import '../../tool/qa/src/paths.dart';
import '../../tool/qa/src/process_runner.dart';
import '../../tool/qa/src/runner.dart';
import 'fake_process_runner.dart';

void main() {
  group('parseXcconfigValue', () {
    const text =
        '// The application\'s name.\n'
        'PRODUCT_NAME = ANTA\n'
        '\n'
        'PRODUCT_BUNDLE_IDENTIFIER = com.alexzamfir.anta\n'
        'PRODUCT_COPYRIGHT = Copyright © 2026 Alex Zamfir. All rights reserved.\n';

    test('reads a value and ignores comments', () {
      expect(parseXcconfigValue(text, 'PRODUCT_NAME'), 'ANTA');
      expect(
        parseXcconfigValue(text, 'PRODUCT_BUNDLE_IDENTIFIER'),
        'com.alexzamfir.anta',
      );
      expect(parseXcconfigValue(text, 'MISSING'), isNull);
    });

    test('a key that prefixes another is not confused with it', () {
      expect(parseXcconfigValue(text, 'PRODUCT'), isNull);
    });
  });

  group('parsePsPids', () {
    const listing =
        '  412 /sbin/launchd\n'
        '16257 /Users/alex/anta/build/macos/Build/Products/Debug/ANTA.app/Contents/MacOS/ANTA\n'
        '16300 /Applications/Utilities/Terminal.app/Contents/MacOS/Terminal\n'
        '16301 /Users/alex/anta/build/macos/Build/Products/Debug/ANTA.app/Contents/MacOS/ANTA\n';

    test('matches only the exact executable path', () {
      expect(
        parsePsPids(
          listing,
          '/Users/alex/anta/build/macos/Build/Products/Debug/ANTA.app/Contents/MacOS/ANTA',
        ),
        [16257, 16301],
      );
      expect(parsePsPids(listing, '/nope'), isEmpty);
    });
  });

  test('macosContainerDocuments is the sandbox Documents folder', () {
    expect(
      macosContainerDocuments('/Users/alex', 'com.alexzamfir.anta'),
      [
        '/Users/alex',
        'Library',
        'Containers',
        'com.alexzamfir.anta',
        'Data',
        'Documents',
      ].join(Platform.pathSeparator),
    );
  });

  group('engine switches', () {
    test('Android extras carry the port and the debug flags', () {
      final extras = androidLaunchExtras(5555);
      expect(extras, containsAllInOrder(['--ei', 'vm-service-port', '5555']));
      expect(
        extras,
        containsAllInOrder(['--ez', 'disable-service-auth-codes', 'true']),
      );
      expect(
        extras,
        containsAllInOrder(['--ez', 'enable-checked-mode', 'true']),
      );
    });

    test('iOS argv uses the double-dash switch form', () {
      expect(iosLaunchArguments(5555), contains('--vm-service-port=5555'));
      expect(
        iosLaunchArguments(5555),
        contains('--disable-service-auth-codes'),
      );
      expect(iosLaunchArguments(5555), contains('--enable-checked-mode'));
    });

    test(
      'desktop env numbers the switches the way the embedding reads them',
      () {
        final env = desktopEngineEnvironment(5555);
        final count = int.parse(env['FLUTTER_ENGINE_SWITCHES']!);
        expect(count, 5);
        final switches = [
          for (var i = 1; i <= count; i++) env['FLUTTER_ENGINE_SWITCH_$i'],
        ];
        expect(switches, contains('vm-service-port=5555'));
        expect(switches, contains('disable-service-auth-codes=true'));
        expect(switches, contains('enable-dart-profiling=true'));
      },
    );
  });

  group('parseOrphanedServices', () {
    test('only development services re-parented to launchd count', () {
      const ps =
          '  100     1 /usr/local/dart development-service --port 0\n'
          '  101   100 /usr/local/dart development-service --port 0\n'
          '  102     1 /Applications/Xcode.app/Contents/MacOS/Xcode\n'
          '  103  4021 dart development-service\n';
      expect(parseOrphanedServices(ps), [100]);
    });
  });

  group('pngSize', () {
    test('reads the IHDR dimensions', () {
      final bytes = <int>[
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0,
        0,
        0,
        13,
        0x49,
        0x48,
        0x44,
        0x52,
        0,
        0,
        0x05,
        0x28,
        0,
        0,
        0x0B,
        0x34,
      ];
      expect(pngSize(bytes), (1320, 2868));
    });

    test('is null for anything that is not a PNG', () {
      expect(pngSize([1, 2, 3]), isNull);
      expect(pngSize(List<int>.filled(30, 0)), isNull);
    });
  });

  group('host-side markers', () {
    late Directory temp;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('qa_markers');
    });

    tearDown(() => temp.deleteSync(recursive: true));

    test('the reset marker is an empty file in the documents dir', () async {
      final docs = '${temp.path}/Documents';
      await dropResetMarkerAt(docs);
      final marker = File('$docs/$resetMarker');
      expect(marker.existsSync(), isTrue);
      expect(marker.lengthSync(), 0);
    });

    test('the seed is copied under the marker name', () async {
      final fixture = File('${temp.path}/seed.json')
        ..writeAsStringSync('{"v":7}');
      final docs = '${temp.path}/Documents';
      await pushSeedTo(docs, fixture.path);
      expect(File('$docs/$seedMarker').readAsStringSync(), '{"v":7}');
    });

    test('a missing fixture is a usage failure', () {
      expect(
        () => pushSeedTo(temp.path, '${temp.path}/nope.json'),
        throwsA(isA<UsageFailure>()),
      );
    });

    test('a container that does not exist yet is refused, never created', () {
      final docs = '${temp.path}/missing/Container/Documents';
      expect(
        () => dropResetMarkerAt(docs, mustExist: true),
        throwsA(
          isA<DeviceFailure>().having(
            (e) => e.message,
            'message',
            contains('launch the app once'),
          ),
        ),
      );
      expect(Directory(docs).existsSync(), isFalse);
    });
  });

  group('MacosDevice', () {
    late Directory temp;
    late QaPaths paths;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('qa_macos');
      File('${temp.path}/pubspec.yaml').writeAsStringSync('name: anta');
      paths = QaPaths(temp.path);
    });

    tearDown(() => temp.deleteSync(recursive: true));

    test('locate reads the product name from AppInfo.xcconfig', () {
      File(paths.macosAppInfo)
        ..createSync(recursive: true)
        ..writeAsStringSync('PRODUCT_NAME = Anta Desktop\n');
      final device = MacosDevice.locate(
        paths: paths,
        runner: FakeProcessRunner(),
      );
      expect(device.productName, 'Anta Desktop');
      expect(device.bundlePath, endsWith('Anta Desktop.app'));
      // The device joins with the host's separator, so the suite on Windows
      // sees backslashes where the Mac sees slashes.
      expect(
        device.executablePath,
        endsWith(
          ['Contents', 'MacOS', 'Anta Desktop'].join(Platform.pathSeparator),
        ),
      );
    });

    test('locate falls back to the default product name', () {
      final device = MacosDevice.locate(
        paths: paths,
        runner: FakeProcessRunner(),
      );
      expect(device.productName, 'ANTA');
    });

    test('appPid reads ps for the built executable', () async {
      final fake = FakeProcessRunner();
      final device = MacosDevice(
        paths: paths,
        runner: fake,
        productName: 'ANTA',
        environment: const {'HOME': '/Users/alex'},
      );
      fake.script(
        '/bin/ps -axo pid=,comm=',
        RunOutcome(0, '77 ${device.executablePath}\n78 /bin/zsh', ''),
      );
      expect(await device.appPid(), 77);
      expect(await device.isInstalled(), isFalse);
    });

    test(
      'documentsDir prefers what the agent reported and remembers it',
      () async {
        final device = MacosDevice(
          paths: paths,
          runner: FakeProcessRunner(),
          productName: 'ANTA',
          environment: const {'HOME': '/Users/alex'},
        );
        expect(
          await device.documentsDir(),
          macosContainerDocuments('/Users/alex', 'com.alexzamfir.anta'),
        );
        expect(File(paths.documentsCache('macos')).existsSync(), isFalse);
      },
    );

    test('a native screenshot is refused with the agent as the answer', () {
      final device = MacosDevice(
        paths: paths,
        runner: FakeProcessRunner(),
        productName: 'ANTA',
      );
      expect(device.screencapPng, throwsA(isA<UnsupportedOnPlatform>()));
    });

    test('takes no marker from outside, where the system refuses it', () async {
      final device = MacosDevice(
        paths: paths,
        runner: FakeProcessRunner(),
        productName: 'ANTA',
      );
      for (final write in [
        device.dropResetMarker,
        () => device.pushSeed('seed.json'),
        device.discardPendingSeed,
      ]) {
        await expectLater(write(), throwsA(isA<UnsupportedOnPlatform>()));
      }
    });

    group('the phone-layout switch', () {
      test('is the variable the app reads, and only on asks for it', () {
        expect(phoneLayoutVariable, MacLayout.phoneLayoutVariable);
        bool requested(bool? phoneLayout) =>
            MacLayout.phoneLayoutRequested(phoneLayoutEnvironment(phoneLayout));
        expect(requested(true), isTrue);
        expect(requested(false), isFalse);
        expect(phoneLayoutEnvironment(false), isNotEmpty);
        expect(phoneLayoutEnvironment(null), isEmpty);
      });

      test('reaches the process a launch starts', () async {
        final device = MacosDevice(
          paths: paths,
          runner: FakeProcessRunner(),
          productName: 'ANTA',
        );
        // Stands in for the app: it says what it was given and exits.
        File(device.executablePath)
          ..createSync(recursive: true)
          ..writeAsStringSync(
            '#!/bin/sh\necho "layout=[\$$phoneLayoutVariable]"\n',
          );
        Process.runSync('chmod', ['+x', device.executablePath]);

        Future<String> said(bool? phoneLayout) async {
          await device.launchApp(vmServicePort: 1, phoneLayout: phoneLayout);
          final log = File(paths.appLog);
          for (var i = 0; i < 100; i++) {
            final text = log.readAsStringSync();
            if (text.endsWith('\n')) return text.trim();
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
          return 'nothing within 5 s';
        }

        expect(await said(true), 'layout=[1]');
        expect(await said(false), 'layout=[0]');
        final inherited = Platform.environment[phoneLayoutVariable] ?? '';
        expect(await said(null), 'layout=[$inherited]');
      }, skip: Platform.isWindows ? 'the app is started by /bin/sh' : false);

      test('is exported to flutter by a run, which hands it on', () {
        final script = writeLaunchWrapper(
          paths: paths,
          flutterExecutable: 'flutter',
          arguments: const ['run'],
          environment: phoneLayoutEnvironment(true),
        ).readAsStringSync();
        final export = script.indexOf(phoneLayoutVariable);
        expect(export, isNonNegative);
        expect(export, lessThan(script.indexOf('flutter')));
      });

      test('reaches the app through a relaunch', () async {
        Future<bool?> launched(List<String> flags) async {
          final mac = _LaunchedMac(paths);
          final runner = QaCommandRunner(
            contextFactory: (results) =>
                _DeviceContext(results, mac, paths: paths),
            commands: [RelaunchCommand()],
          )..lineSink = (line, {required prefix, required isError}) {};
          await expectLater(
            runner.run(['-d', 'macos', 'relaunch', ...flags]),
            throwsA(isA<_Launched>()),
          );
          return mac.phoneLayout;
        }

        expect(await launched(const ['--phone-layout']), isTrue);
        expect(await launched(const ['--no-phone-layout']), isFalse);
        expect(await launched(const []), isNull);
      });

      test('starts again an app that is up in the other layout, and only '
          'that one', () async {
        Future<List<String>> launched(
          List<String> flags, {
          required bool macLayout,
        }) async {
          final mac = _LaunchedMac(paths)..pid = 7;
          final runner = QaCommandRunner(
            contextFactory: (results) => _DeviceContext(
              results,
              mac,
              paths: paths,
              macLayout: macLayout,
            ),
            commands: [LaunchCommand()],
          )..lineSink = (line, {required prefix, required isError}) {};
          await expectLater(
            runner.run(['-d', 'macos', 'launch', ...flags]),
            throwsA(isA<_Launched>()),
          );
          return mac.events;
        }

        const phone = ['--phone-layout'];
        const mac = ['--no-phone-layout'];
        expect(await launched(phone, macLayout: true), [
          'stopped',
          'launched, phone=true',
        ]);
        expect(await launched(mac, macLayout: false), [
          'stopped',
          'launched, phone=false',
        ]);
        expect(await launched(phone, macLayout: false), ['to the front']);
        expect(await launched(mac, macLayout: true), ['to the front']);
        expect(await launched(const [], macLayout: true), ['to the front']);
      });

      test('reaches the launch through a run', () async {
        Future<Map<String, String>?> launched(List<String> flags) async {
          final verb = _LaunchedRun();
          final runner = QaCommandRunner(
            contextFactory: (results) =>
                _DeviceContext(results, _LaunchedMac(paths), paths: paths),
            commands: [verb],
          )..lineSink = (line, {required prefix, required isError}) {};
          // Without the flag the verb looks for this host's own runs to end.
          await expectLater(
            runner.run(['run', '--no-kill-previous', ...flags]),
            throwsA(isA<_Launched>()),
          );
          return verb.environment;
        }

        expect(
          await launched(const ['--phone-layout']),
          phoneLayoutEnvironment(true),
        );
        expect(
          await launched(const ['--no-phone-layout']),
          phoneLayoutEnvironment(false),
        );
        expect(await launched(const []), isEmpty);
      });

      // Read, not run: past this call is the host's own flutter.
      test('is handed on by the launch of a run', () {
        final source = File('tool/qa/qa.dart').readAsStringSync();
        final verb = source.indexOf('abstract class LaunchingCommand');
        final start = source.indexOf('await launchDetached(', verb);
        expect(verb, isNonNegative);
        expect(start, greaterThan(verb));
        expect(
          source.substring(start, source.indexOf(');', start)),
          contains('environment: environment,'),
        );
      });

      test('reaches the flutter a run starts', () async {
        final flutter = File('${temp.path}/flutter')
          ..writeAsStringSync(
            '#!/bin/sh\n'
            'echo "layout=[\$$phoneLayoutVariable]"\n'
            'echo "Serving the Dart Tooling Daemon at ws://127.0.0.1:1/a"\n'
            'echo "Dart VM Service is available at: http://127.0.0.1:2/b"\n',
          );
        Process.runSync('chmod', ['+x', flutter.path]);

        await launchDetached(
          paths: paths,
          flutterExecutable: flutter.path,
          arguments: const ['run'],
          environment: phoneLayoutEnvironment(true),
          timeout: const Duration(seconds: 20),
        );
        expect(File(paths.runLog).readAsStringSync(), contains('layout=[1]'));
      }, skip: Platform.isWindows ? 'flutter is a shell script here' : false);

      test('goes with a bringToFront by name, since `open` hands on no '
          'variable: what is asked, else what the shell says', () async {
        Future<List<String>> opened(
          bool? phoneLayout, {
          Map<String, String> environment = const {},
        }) async {
          final runner = FakeProcessRunner();
          final device = MacosDevice(
            paths: paths,
            runner: runner,
            productName: 'ANTA',
            environment: environment,
          );
          await device.bringToFront(phoneLayout: phoneLayout);
          final call = runner.calls.single;
          expect(call.executable, '/usr/bin/open');
          expect(call.arguments.last, device.bundlePath);
          return call.arguments.sublist(0, call.arguments.length - 1);
        }

        const shell = {phoneLayoutVariable: '1'};
        expect(await opened(null), isEmpty);
        expect(await opened(true), ['--env', '$phoneLayoutVariable=1']);
        expect(await opened(null, environment: shell), [
          '--env',
          '$phoneLayoutVariable=1',
        ]);
        expect(await opened(false, environment: shell), [
          '--env',
          '$phoneLayoutVariable=0',
        ]);
      });

      test('is a flag of every verb that starts the app, unset by default, '
          'and says it is ignored on a phone', () async {
        final said = <String>[];
        Future<bool?> asked(Device device, List<String> flags) async {
          said.clear();
          final verb = _LayoutVerb();
          final runner =
              QaCommandRunner(
                  contextFactory: (results) => _DeviceContext(results, device),
                  commands: [verb],
                )
                ..lineSink = (line, {required prefix, required isError}) =>
                    said.add(line);
          await runner.run(['layout-test', ...flags]);
          return verb.asked;
        }

        final mac = MacosDevice(
          paths: paths,
          runner: FakeProcessRunner(),
          productName: 'ANTA',
        );
        expect(await asked(mac, const []), isNull);
        expect(await asked(mac, const ['--phone-layout']), isTrue);
        expect(await asked(mac, const ['--no-phone-layout']), isFalse);
        expect(said, isEmpty);

        for (final kind in [DeviceKind.android, DeviceKind.ios]) {
          final phone = _PhoneDevice(kind);
          expect(await asked(phone, const []), isNull);
          expect(said, isEmpty);
          expect(await asked(phone, const ['--phone-layout']), isNull);
          expect(said.single, startsWith('note: --phone-layout ignored'));
        }

        final verbs = QaCommandRunner().commands;
        for (final name in ['run', 'relaunch', 'launch', 'pass']) {
          expect(
            verbs[name]!.argParser.options.keys,
            contains('phone-layout'),
            reason: name,
          );
        }
      });
    });
  });
}

class _LayoutVerb extends QaCommand with PhoneLayoutOption {
  _LayoutVerb() {
    addPhoneLayoutOption(argParser);
  }

  bool? asked;

  @override
  String get name => 'layout-test';

  @override
  String get description => 'keeps what the layout flag asks of the device';

  @override
  Future<int> run() async {
    asked = phoneLayoutFor(await context.device());
    return 0;
  }
}

class _DeviceContext extends QaContext {
  _DeviceContext(super.globalResults, this.dev, {super.paths, this.macLayout});

  final Device dev;

  /// What the running app's agent says it draws; null is no agent.
  final bool? macLayout;

  @override
  Future<AgentInfo?> agentInfoOrNull({bool refresh = false}) async =>
      macLayout == null
      ? null
      : AgentInfo.fromJson({AgentKeys.macLayout: macLayout});

  @override
  Future<Device> device() async => dev;
}

/// Ends a verb where the app or the flutter it asked for would start.
class _Launched implements Exception {}

class _LaunchedMac extends MacosDevice {
  _LaunchedMac(QaPaths paths)
    : super(paths: paths, runner: FakeProcessRunner(), productName: 'ANTA');

  bool? phoneLayout;

  /// The running process, if any, and what was done to it.
  int? pid;
  final List<String> events = [];

  @override
  Future<bool> isInstalled() async => true;

  @override
  Future<int?> appPid() async => pid;

  @override
  Future<void> forceStop() async => events.add('stopped');

  @override
  Future<void> bringToFront({bool? phoneLayout}) async {
    events.add('to the front');
    throw _Launched();
  }

  @override
  Future<AppLaunch> launchApp({
    required int vmServicePort,
    int? previousVmServicePort,
    bool? phoneLayout,
  }) async {
    this.phoneLayout = phoneLayout;
    events.add('launched, phone=$phoneLayout');
    throw _Launched();
  }
}

class _LaunchedRun extends RunAppCommand {
  Map<String, String>? environment;

  @override
  Future<int> launch(
    String command, {
    List<String> extraArgs = const [],
    Map<String, String> environment = const {},
  }) async {
    this.environment = environment;
    throw _Launched();
  }
}

class _PhoneDevice implements Device {
  _PhoneDevice(this.kind);

  @override
  final DeviceKind kind;

  @override
  String get label => kind.label;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
