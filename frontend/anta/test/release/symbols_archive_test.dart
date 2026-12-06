import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/qa/src/paths.dart';
import '../../tool/release/src/abi.dart';
import '../../tool/release/src/build_identity.dart';
import '../../tool/release/src/errors.dart';
import '../../tool/release/src/symbols_archive.dart';

const BuildIdentity _identity = BuildIdentity(
  buildNumber: 26120614,
  commit: '1252c7f6',
  dirty: false,
);

void main() {
  test('symbolsFileNames: one ABI its own file, a fat APK all three', () {
    expect(symbolsFileNames(TargetAbi.arm64), ['app.android-arm64.symbols']);
    expect(symbolsFileNames(TargetAbi.all), [
      'app.android-arm64.symbols',
      'app.android-arm.symbols',
      'app.android-x64.symbols',
    ]);
  });

  group('planSymbolArchive', () {
    String debugInfo(String name) =>
        joinPath('/p', ['build', 'debug-info', name]);
    final mapping = joinPath('/p', mappingPathParts);

    test('arm64 copies its own file, never a stale one of another ABI', () {
      final present = {
        debugInfo('app.android-arm64.symbols'),
        debugInfo('app.android-arm.symbols'),
        debugInfo('app.android-x64.symbols'),
        mapping,
      };
      final plan = planSymbolArchive(
        projectRoot: '/p',
        abi: TargetAbi.arm64,
        identity: _identity,
        exists: present.contains,
      );
      expect(plan.symbolFiles, [debugInfo('app.android-arm64.symbols')]);
      expect(plan.mappingFile, mapping);
      expect(
        plan.folder,
        joinPath('/p', ['release-symbols', '26120614-1252c7f6']),
      );
    });

    test('a fat APK copies the three', () {
      final plan = planSymbolArchive(
        projectRoot: '/p',
        abi: TargetAbi.all,
        identity: _identity,
        exists: (_) => true,
      );
      expect(plan.symbolFiles, hasLength(3));
    });

    test('a symbols file the build should have written fails it', () {
      expect(
        () => planSymbolArchive(
          projectRoot: '/p',
          abi: TargetAbi.all,
          identity: _identity,
          exists: (path) => !path.endsWith('app.android-x64.symbols'),
        ),
        throwsA(
          isA<BuildFailure>().having(
            (e) => e.message,
            'message',
            contains('app.android-x64.symbols'),
          ),
        ),
      );
    });

    test('a missing mapping.txt is no failure', () {
      final plan = planSymbolArchive(
        projectRoot: '/p',
        abi: TargetAbi.arm64,
        identity: _identity,
        exists: (path) => path != mapping,
      );
      expect(plan.mappingFile, isNull);
    });
  });

  test('describeArchivedBuild says what the folder was', () {
    final text = describeArchivedBuild(
      identity: const BuildIdentity(
        buildNumber: 26120614,
        commit: '1252c7f6',
        dirty: true,
      ),
      buildName: '1.0.0',
      abi: TargetAbi.arm64,
      builtAt: DateTime.utc(2026, 12, 6, 14, 3),
      apkBytes: 3 * 1024 * 1024,
      releaseSigned: true,
    );
    expect(text, contains('build number: 26120614\n'));
    expect(text, contains('build name: 1.0.0\n'));
    expect(text, contains('uncommitted changes: yes\n'));
    expect(text, contains('abi: arm64-v8a\n'));
    expect(text, contains('built: 2026-12-06T14:03:00.000Z\n'));
    expect(text, contains('apk size: 3145728 bytes (3.0 MB)\n'));
    expect(text, contains('signed: release\n'));
    expect(
      describeArchivedBuild(
        identity: _identity,
        buildName: null,
        abi: TargetAbi.all,
        builtAt: DateTime.utc(2026),
        apkBytes: 1,
        releaseSigned: false,
      ),
      allOf(isNot(contains('build name')), contains('signed: debug')),
    );
  });

  group('on disk', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('anta_symbols'));
    tearDown(() => root.deleteSync(recursive: true));

    void write(List<String> parts, String text) {
      File(joinPath(root.path, parts))
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
    }

    test('writes the symbols, a gzipped map and build.txt, afresh', () async {
      write(['build', 'debug-info', 'app.android-arm64.symbols'], 'arm64');
      write(['build', 'debug-info', 'app.android-arm.symbols'], 'stale');
      write(mappingPathParts, 'a.b -> c:\n');
      write(['release-symbols', _identity.name, 'leftover.txt'], 'old');
      final plan = planSymbolArchive(
        projectRoot: root.path,
        abi: TargetAbi.arm64,
        identity: _identity,
        exists: (path) => File(path).existsSync(),
      );
      await writeSymbolArchive(plan, buildInfo: 'build number: 26120614\n');
      final folder = Directory(plan.folder);
      final names =
          folder
              .listSync()
              .map((e) => e.path.split(RegExp(r'[\\/]')).last)
              .toList()
            ..sort();
      expect(names, [
        'app.android-arm64.symbols',
        'build.txt',
        'mapping.txt.gz',
      ]);
      final unzipped = gzip.decode(
        File(joinPath(plan.folder, ['mapping.txt.gz'])).readAsBytesSync(),
      );
      expect(utf8.decode(unzipped), 'a.b -> c:\n');
      expect(symbolsArchiveUsage(root.path).builds, 1);
    });

    test('lists the archive newest first and ignores files', () {
      write(['release-symbols', '26120614-1252c7f6', 'build.txt'], '');
      write(['release-symbols', '26120709-aaaaaaaa', 'build.txt'], '');
      write(['release-symbols', 'notes.txt'], '');
      expect(listArchivedBuilds(root.path), [
        '26120709-aaaaaaaa',
        '26120614-1252c7f6',
      ]);
      final usage = symbolsArchiveUsage(root.path);
      expect(usage.builds, 2);
    });

    test('no archive yet lists nothing', () {
      expect(listArchivedBuilds(root.path), isEmpty);
      expect(symbolsArchiveUsage(root.path), (builds: 0, bytes: 0));
    });
  });

  test('orderArchivedBuilds: by number numerically, then name', () {
    expect(
      orderArchivedBuilds([
        '9-nogit',
        '26120614-1252c7f6',
        '26120614-1252c7f6-dirty',
        'hand-made',
        '100-abcdef01',
      ]),
      [
        '26120614-1252c7f6-dirty',
        '26120614-1252c7f6',
        '100-abcdef01',
        '9-nogit',
        'hand-made',
      ],
    );
  });

  group('selectArchivedBuild', () {
    const ordered = [
      '26120709-aaaaaaaa',
      '26120614-1252c7f6-dirty',
      '26120614-1252c7f6',
      '26120500-bbbbbbbb',
    ];

    test('defaults to the newest', () {
      expect(selectArchivedBuild(ordered, null), '26120709-aaaaaaaa');
    });

    test('takes a folder name or a build number that names one', () {
      expect(
        selectArchivedBuild(ordered, '26120614-1252c7f6'),
        '26120614-1252c7f6',
      );
      expect(selectArchivedBuild(ordered, '26120500'), '26120500-bbbbbbbb');
    });

    test('a number archived twice names both', () {
      expect(
        () => selectArchivedBuild(ordered, '26120614'),
        throwsA(
          isA<UsageFailure>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('26120614-1252c7f6-dirty'),
              endsWith(', 26120614-1252c7f6'),
            ),
          ),
        ),
      );
    });

    test('an unknown build and an empty archive are usage errors', () {
      expect(
        () => selectArchivedBuild(ordered, '1'),
        throwsA(isA<UsageFailure>()),
      );
      expect(
        () => selectArchivedBuild(const [], null),
        throwsA(isA<UsageFailure>()),
      );
    });
  });

  group('selectSymbolsFile', () {
    const one = ['build.txt', 'app.android-arm64.symbols', 'mapping.txt.gz'];
    const three = [
      'app.android-arm.symbols',
      'app.android-arm64.symbols',
      'app.android-x64.symbols',
      'build.txt',
    ];

    test('the only symbols file needs no --abi', () {
      expect(selectSymbolsFile(one, null), 'app.android-arm64.symbols');
    });

    test('--abi picks one of several', () {
      expect(selectSymbolsFile(three, 'x64'), 'app.android-x64.symbols');
      expect(selectSymbolsFile(three, 'arm'), 'app.android-arm.symbols');
    });

    test('several without --abi name them', () {
      expect(
        () => selectSymbolsFile(three, null),
        throwsA(
          isA<UsageFailure>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('app.android-arm.symbols'),
              contains('app.android-x64.symbols'),
            ),
          ),
        ),
      );
    });

    test('an --abi the build does not hold, or no symbols at all, fails', () {
      expect(() => selectSymbolsFile(one, 'x64'), throwsA(isA<UsageFailure>()));
      expect(
        () => selectSymbolsFile(const ['build.txt'], null),
        throwsA(isA<UsageFailure>()),
      );
    });
  });
}
