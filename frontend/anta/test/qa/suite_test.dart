import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/qa/qa.dart' show FlowsCommand;
import '../../tool/qa/src/device_select.dart';
import '../../tool/qa/src/errors.dart';
import '../../tool/qa/src/suite.dart';

void main() {
  group('SuiteManifest.parse', () {
    test('defaults: reseed per flow, shardable, no prelude, no settings', () {
      final manifest = SuiteManifest.parse(
        'fixture=tool/qa/fixtures/basic.json\n',
        suite: 'basic',
      );
      expect(manifest.fixture, 'tool/qa/fixtures/basic.json');
      expect(manifest.reseed, ReseedMode.flow);
      expect(manifest.shard, isTrue);
      expect(manifest.prelude, isNull);
      expect(manifest.settings, isEmpty);
    });

    test('every key, comments, blank lines and CRLF', () {
      final manifest = SuiteManifest.parse(
        '# a comment\r\n'
        'fixture=tool/qa/fixtures/alerts.json\r\n'
        '\r\n'
        'reseed=suite\r\n'
        'shard=no\r\n'
        'settings=locale=de\r\n'
        'settings=theme_mode=dark\r\n'
        'prelude=_prelude.txt\r\n',
        suite: 'alerts',
      );
      expect(manifest.reseed, ReseedMode.suite);
      expect(manifest.shard, isFalse);
      expect(manifest.settings, ['locale=de', 'theme_mode=dark']);
      expect(manifest.prelude, '_prelude.txt');
    });

    test('an empty manifest parses, with no fixture', () {
      expect(SuiteManifest.parse('', suite: 's').fixture, isNull);
    });

    Matcher usage(String fragment) => throwsA(
      isA<UsageFailure>().having(
        (e) => e.message,
        'message',
        contains(fragment),
      ),
    );

    test('an unknown key is refused, naming the line and the known keys', () {
      expect(
        () =>
            SuiteManifest.parse('fixture=a.json\nreseeds=flow\n', suite: 'cal'),
        usage(
          '_suite.txt of "cal", line 2: unknown key "reseeds" (known: fixture, '
          'reseed, shard, settings, prelude, flow_ceiling, layout, platform)',
        ),
      );
    });

    test('flow_ceiling takes seconds above 0, a fraction included', () {
      expect(SuiteManifest.parse('', suite: 's').flowCeiling, isNull);
      expect(
        SuiteManifest.parse('flow_ceiling=600', suite: 's').flowCeiling,
        const Duration(minutes: 10),
      );
      expect(
        SuiteManifest.parse('flow_ceiling=2.5', suite: 's').flowCeiling,
        const Duration(milliseconds: 2500),
      );
      for (final bad in ['0', '-5', 'soon', 'NaN', 'Infinity']) {
        expect(
          () => SuiteManifest.parse('flow_ceiling=$bad', suite: 's'),
          usage('flow_ceiling takes a number of seconds above 0 (got "$bad")'),
          reason: bad,
        );
      }
    });

    test('without platform= every flow runs everywhere', () {
      final manifest = SuiteManifest.parse('fixture=f.json', suite: 's');
      for (final kind in DeviceKind.values) {
        expect(manifest.refusal(kind), isNull);
        expect(manifest.skipReason('00_open', kind), isNull);
      }
    });

    test('platform= says where the suite runs, or one flow of it', () {
      final manifest = SuiteManifest.parse(
        'platform=macos, android\n'
        'platform=11_tier1_sheets: android,ios\n'
        'platform=14_quick_alarm.txt: android\n',
        suite: 's',
      );
      expect(manifest.refusal(DeviceKind.macos), isNull);
      expect(manifest.refusal(DeviceKind.ios), 'runs on macos, android only');
      expect(manifest.skipReason('00_open', DeviceKind.macos), isNull);
      expect(
        manifest.skipReason('11_tier1_sheets', DeviceKind.macos),
        'runs on android, ios only',
      );
      expect(manifest.skipReason('11_tier1_sheets', DeviceKind.ios), isNull);
      expect(
        manifest.skipReason('14_quick_alarm', DeviceKind.ios),
        'runs on android only',
      );
    });

    test('platform= refuses a name that is no platform and a second word on '
        'the same flow', () {
      for (final bad in ['mac', 'android,', '00_open:', '00_open: windows']) {
        expect(
          () => SuiteManifest.parse('platform=$bad', suite: 's'),
          usage('platform takes android, ios, macos'),
          reason: bad,
        );
      }
      expect(
        () => SuiteManifest.parse('platform=ios\nplatform=ios', suite: 's'),
        usage('"platform" is set twice for the suite'),
      );
      expect(
        () =>
            SuiteManifest.parse('platform=a: ios\nplatform=a: ios', suite: 's'),
        usage('"platform" is set twice for a'),
      );
    });

    test('layout= names one of the Mac app\'s two', () {
      SuiteLayout? layout(String text) =>
          SuiteManifest.parse(text, suite: 's').layout;
      expect(layout(''), isNull);
      expect(layout('layout=mac'), SuiteLayout.mac);
      expect(layout('layout=phone'), SuiteLayout.phone);
      expect(
        () => layout('layout=tablet'),
        usage('layout must be mac or phone (got "tablet")'),
      );
    });

    test('bad values are refused', () {
      expect(
        () => SuiteManifest.parse('reseed=always', suite: 's'),
        usage('reseed must be flow, suite or none (got "always")'),
      );
      expect(
        () => SuiteManifest.parse('shard=true', suite: 's'),
        usage('shard must be yes or no (got "true")'),
      );
      expect(
        () => SuiteManifest.parse('settings=locale', suite: 's'),
        usage('--setting takes key=value'),
      );
      expect(
        () => SuiteManifest.parse('fixture=', suite: 's'),
        usage('"fixture" has no value'),
      );
      expect(
        () => SuiteManifest.parse('just words', suite: 's'),
        usage('expected key=value'),
      );
    });

    test('a key other than settings may appear once', () {
      expect(
        () => SuiteManifest.parse('reseed=flow\nreseed=none', suite: 's'),
        usage('"reseed" is set twice'),
      );
    });

    test('the shipped manifests parse to what their suites need', () {
      final flows = 'tool/qa/flows';
      final calendar = SuiteManifest.load(flows, 'calendar');
      expect(calendar.fixture, 'tool/qa/fixtures/calendar.json');
      expect(calendar.reseed, ReseedMode.flow);
      expect(calendar.shard, isTrue);
      expect(File('$flows/calendar/${calendar.prelude}').existsSync(), isTrue);
      for (final suite in ['alerts', 'alerts_pair']) {
        final manifest = SuiteManifest.load(flows, suite);
        expect(manifest.fixture, 'tool/qa/fixtures/$suite.json');
        expect(File(manifest.fixture!).existsSync(), isTrue);
        expect(manifest.reseed, ReseedMode.suite);
        expect(manifest.shard, isFalse);
        expect(manifest.prelude, isNull);
      }
    });

    test(
      'a suite without a manifest is a usage failure that names qa flows',
      () {
        expect(
          () => SuiteManifest.load('tool/qa/flows', 'nope'),
          usage('qa flows nope'),
        );
      },
    );
  });

  group('flow selection', () {
    final flows = [for (var i = 0; i < 26; i++) i.toString().padLeft(2, '0')];
    const shardable = SuiteManifest(suite: 'calendar');
    const whole = SuiteManifest(suite: 'alerts', shard: false);

    test('parseShard takes 1-based i/n', () {
      expect(parseShard('2/3'), (2, 3));
      for (final bad in [
        '0/3',
        '4/3',
        '1/0',
        '3',
        'a/b',
        '1/3/1',
        '${'9' * 40}/3',
        '1/${'9' * 40}',
      ]) {
        expect(
          () => parseShard(bad),
          throwsA(isA<UsageFailure>()),
          reason: bad,
        );
      }
    });

    test('1/3, 2/3 and 3/3 partition the flows and cover all of them', () {
      final shards = [
        for (var i = 1; i <= 3; i++)
          selectFlows(
            flows.reversed.toList(),
            manifest: shardable,
            shard: (i, 3),
          ),
      ];
      expect(shards[0].take(3), ['00', '03', '06']);
      expect(shards[1].take(3), ['01', '04', '07']);
      expect(shards[2].take(3), ['02', '05', '08']);
      expect(shards.map((s) => s.length), [9, 9, 8]);
      final all = shards.expand((s) => s).toList()..sort();
      expect(all, flows);
      expect(all.toSet().length, flows.length);
    });

    test('a suite that says shard=no refuses n > 1 but runs as 1/1', () {
      expect(
        () => selectFlows(flows, manifest: whole, shard: (1, 2)),
        throwsA(
          isA<UsageFailure>().having(
            (e) => e.message,
            'message',
            contains('shard=no'),
          ),
        ),
      );
      expect(selectFlows(flows, manifest: whole, shard: (1, 1)), flows);
    });

    test(
      'named flows run in name order, .txt or not, and the shard applies after',
      () {
        expect(
          selectFlows(
            flows,
            manifest: shardable,
            wanted: ['19', '03.txt', '20'],
          ),
          ['03', '19', '20'],
        );
        expect(
          selectFlows(
            flows,
            manifest: shardable,
            wanted: ['19', '03', '20'],
            shard: (2, 2),
          ),
          ['19'],
        );
      },
    );

    test('an unknown flow name is refused with the ones there are', () {
      expect(
        () => selectFlows(['00_open'], manifest: shardable, wanted: ['01_new']),
        throwsA(
          isA<UsageFailure>().having(
            (e) => e.message,
            'message',
            contains('no flow "01_new" in "calendar" (have: 00_open)'),
          ),
        ),
      );
    });
  });

  test('layoutMismatch names the layout in force, the one needed and the way '
      'there', () {
    String? mismatch(SuiteLayout needed, {bool? macLayout}) =>
        layoutMismatch(needed: needed, macLayout: macLayout);
    expect(mismatch(SuiteLayout.mac, macLayout: true), isNull);
    expect(mismatch(SuiteLayout.phone, macLayout: false), isNull);
    expect(
      mismatch(SuiteLayout.mac, macLayout: false),
      allOf(
        contains("in the phone's layout and these flows need the Mac's"),
        contains('--no-phone-layout'),
      ),
    );
    expect(
      mismatch(SuiteLayout.phone, macLayout: true),
      contains('relaunch --phone-layout -d macos'),
    );
    expect(mismatch(SuiteLayout.mac), contains('does not say which layout'));
  });

  group('suite files are not flows', () {
    late Directory flowsDir;

    setUp(() {
      flowsDir = Directory.systemTemp.createTempSync('anta_qa_suite_');
      final suite = Directory('${flowsDir.path}/demo')..createSync();
      for (final name in [
        '_suite.txt',
        '_prelude.txt',
        '00_open.txt',
        '01_next.txt',
        'notes.md',
      ]) {
        File('${suite.path}/$name').writeAsStringSync(
          name == '_suite.txt'
              ? 'fixture=f.json\nprelude=_prelude.txt\n'
              : 'wait id:x\n',
        );
      }
    });

    tearDown(() => flowsDir.deleteSync(recursive: true));

    test('isFlowFileName and flowNameOf', () {
      expect(isFlowFileName('00_open.txt'), isTrue);
      expect(isFlowFileName('_suite.txt'), isFalse);
      expect(isFlowFileName('_prelude.txt'), isFalse);
      expect(isFlowFileName('notes.md'), isFalse);
      expect(flowNameOf('00_open.txt'), '00_open');
    });

    test('qa flows leaves _*.txt out of a directory run', () {
      final files = FlowsCommand.resolveFlows(
        flowsDir.path,
        'demo',
      ).map((f) => f.uri.pathSegments.last).toList();
      expect(files, ['00_open.txt', '01_next.txt']);
    });

    test(
      'qa flows runs the prelude before a whole directory and its first flow',
      () {
        expect(
          FlowsCommand.preludeFor(flowsDir.path, 'demo')!.uri.pathSegments.last,
          '_prelude.txt',
        );
        for (final first in [
          'demo/00_open',
          'demo/00_open.txt',
          r'demo\00_open',
        ]) {
          expect(
            FlowsCommand.preludeFor(
              flowsDir.path,
              first,
            )!.uri.pathSegments.last,
            '_prelude.txt',
            reason: first,
          );
        }
        expect(FlowsCommand.preludeFor(flowsDir.path, 'demo/01_next'), isNull);
      },
    );

    test('--prelude runs it before any single flow', () {
      expect(
        FlowsCommand.preludeFor(
          flowsDir.path,
          'demo/01_next',
          force: true,
        )!.uri.pathSegments.last,
        '_prelude.txt',
      );
    });

    test('a directory without a manifest has no prelude', () {
      Directory('${flowsDir.path}/bare').createSync();
      expect(FlowsCommand.preludeFor(flowsDir.path, 'bare'), isNull);
    });
  });
}
