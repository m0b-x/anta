import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/qa/src/errors.dart';
import '../../tool/qa/src/paths.dart';
import '../../tool/qa/src/process_runner.dart';
import '../../tool/release/src/build_identity.dart';
import '../qa/fake_process_runner.dart';

void main() {
  group('buildNumberAt', () {
    test('is the UTC hour as yyMMddHH', () {
      expect(buildNumberAt(DateTime.utc(2026, 12, 6, 14, 59, 59)), 26120614);
    });

    test('pads the two-digit year, month, day and hour', () {
      expect(buildNumberAt(DateTime.utc(2031, 1, 2, 3)), 31010203);
    });

    test('a local time counts in UTC', () {
      final local = DateTime.utc(2026, 12, 6, 14).toLocal();
      expect(buildNumberAt(local), 26120614);
    });

    test('midnight UTC is hour 00, New Year rolls the year over', () {
      expect(buildNumberAt(DateTime.utc(2026, 12, 7)), 26120700);
      expect(buildNumberAt(DateTime.utc(2026, 12, 31, 23)), 26123123);
      expect(buildNumberAt(DateTime.utc(2027)), 27010100);
      expect(
        buildNumberAt(DateTime.utc(2027)),
        greaterThan(buildNumberAt(DateTime.utc(2026, 12, 31, 23))),
      );
    });
  });

  group('parseBuildNumber', () {
    test('takes a stamp from the first of 2026 to the last of 2099', () {
      expect(minBuildNumber, buildNumberAt(DateTime.utc(2026)));
      expect(maxBuildNumber, buildNumberAt(DateTime.utc(2099, 12, 31, 23)));
      expect(parseBuildNumber('26010100'), minBuildNumber);
      expect(parseBuildNumber(' 26120614 '), 26120614);
      expect(parseBuildNumber('99123123'), maxBuildNumber);
    });

    test('refuses a number outside the stamps, or not a number', () {
      for (final value in [
        '1',
        '42',
        '26010099',
        '99123124',
        '2100000000',
        '-3',
        'abc',
        '1.5',
        '',
      ]) {
        expect(
          () => parseBuildNumber(value),
          throwsA(
            isA<UsageFailure>().having(
              (e) => e.message,
              'message',
              contains('UTC hour as yyMMddHH'),
            ),
          ),
          reason: value,
        );
      }
    });

    test("the Gradle guard's floor is minBuildNumber", () {
      final gradle = File(
        joinPath(Directory.current.path, [
          'android',
          'app',
          'build.gradle.kts',
        ]),
      ).readAsStringSync();
      final floor = RegExp(
        r'^val firstStampedVersionCode = (\d+)\s*$',
        multiLine: true,
      ).firstMatch(gradle);
      expect(floor, isNotNull);
      expect(int.parse(floor!.group(1)!), minBuildNumber);
      expect(gradle, contains('flutter.versionCode < firstStampedVersionCode'));
    });
  });

  test('pubspecBuildName reads the name before the +', () {
    expect(pubspecBuildName('name: anta\nversion: 1.0.0+1\n'), '1.0.0');
    expect(pubspecBuildName('version: 2.3.4\r\n'), '2.3.4');
    expect(pubspecBuildName('name: anta\n'), isNull);
  });

  group('readBuildIdentity', () {
    const head = 'git rev-parse --short=8 HEAD';
    const diff = 'git diff --quiet HEAD';
    final startedAt = DateTime.utc(2026, 12, 6, 14, 36, 5);

    test('a clean tree is <number>-<mmss>-<commit>', () async {
      final runner = FakeProcessRunner()
        ..script(head, const RunOutcome(0, '1252c7f6\n', ''));
      final identity = await readBuildIdentity(
        buildNumber: 26120614,
        startedAt: startedAt,
        runner: runner,
        projectRoot: '.',
      );
      expect(identity.name, '26120614-3605-1252c7f6');
      expect(identity.describe(), 'Build 26120614, commit 1252c7f6');
      expect(runner.lines, [head, diff]);
    });

    test('changed tracked files make it -dirty', () async {
      final runner = FakeProcessRunner()
        ..script(head, const RunOutcome(0, '1252c7f6', ''))
        ..script(diff, const RunOutcome(1, '', ''));
      final identity = await readBuildIdentity(
        buildNumber: 26120614,
        startedAt: startedAt,
        runner: runner,
        projectRoot: '.',
      );
      expect(identity.dirty, isTrue);
      expect(identity.name, '26120614-3605-1252c7f6-dirty');
      expect(identity.describe(), endsWith('(uncommitted changes)'));
    });

    test('mmss is the UTC minute and second, padded', () {
      final identity = BuildIdentity(
        buildNumber: 26120700,
        startedAt: DateTime.utc(2026, 12, 7, 0, 4, 9).toLocal(),
        commit: 'abcdef01',
        dirty: false,
      );
      expect(identity.name, '26120700-0409-abcdef01');
    });

    test('no repository is nogit, and the build goes on', () async {
      final runner = FakeProcessRunner()
        ..script(
          head,
          const RunOutcome(128, '', 'fatal: not a git repository'),
        );
      final identity = await readBuildIdentity(
        buildNumber: 26120614,
        startedAt: startedAt,
        runner: runner,
        projectRoot: '.',
      );
      expect(identity.name, '26120614-3605-$noGitCommit');
      expect(runner.lines, [head]);
    });

    test('no git binary is nogit too', () async {
      final identity = await readBuildIdentity(
        buildNumber: 26120614,
        startedAt: startedAt,
        runner: _ThrowingRunner(),
        projectRoot: '.',
      );
      expect(identity.commit, noGitCommit);
      expect(identity.dirty, isFalse);
    });
  });
}

class _ThrowingRunner implements ProcessRunner {
  @override
  Future<RunOutcome> run(
    String executable,
    List<String> arguments, {
    Duration timeout = const Duration(seconds: 30),
    bool binary = false,
    String? workingDirectory,
    String? stdin,
  }) async => throw DeviceFailure('cannot run "git": not found');
}
