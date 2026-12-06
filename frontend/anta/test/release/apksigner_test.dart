import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/qa/src/adb.dart';
import '../../tool/qa/src/errors.dart';
import '../../tool/qa/src/paths.dart';
import '../../tool/qa/src/process_runner.dart';
import '../../tool/release/src/apksigner.dart';
import '../../tool/release/src/signing.dart';
import '../qa/fake_process_runner.dart';

const String _other =
    '0000000000000000000000000000000000000000000000000000000000000001';

String _printCerts(String digest) =>
    'WARNING: META-INF/versions/9/OSGI-INF/MANIFEST.MF not protected by '
    'signature. Unauthorized modifications to this JAR entry will not be '
    'detected. Delete or move the entry outside of META-INF/.\n'
    'Signer #1 certificate DN: CN=Alex\n'
    'Signer #1 certificate SHA-256 digest: $digest\n'
    'Signer #1 certificate SHA-1 digest: '
    '0123456789abcdef0123456789abcdef01234567\n'
    'WARNING: META-INF/services/x not protected by signature.\n';

void main() {
  test('build-tools versions order numerically, highest first', () {
    expect(
      orderBuildToolsVersions([
        '9.9.9',
        '36.0.0',
        'notes',
        '36.1.0',
        '35.0.0',
        '36.0.0-rc1',
      ]),
      ['36.1.0', '36.0.0', '36.0.0-rc1', '35.0.0', '9.9.9'],
    );
  });

  group('findApksigner', () {
    late Directory sdk;

    setUp(() => sdk = Directory.systemTemp.createTempSync('anta_sdk'));
    tearDown(() => sdk.deleteSync(recursive: true));

    void install(String version, List<String> fileParts) {
      File(joinPath(sdk.path, ['build-tools', version, ...fileParts]))
        ..createSync(recursive: true)
        ..writeAsStringSync('');
    }

    test('takes the highest build-tools, not the last in string order', () {
      for (final version in ['9.9.9', '36.0.0', '36.1.0']) {
        install(version, ['apksigner']);
      }
      expect(
        findApksigner(
          sdk: SdkTools(environment: {'ANDROID_HOME': sdk.path}),
          windows: false,
        ),
        joinPath(sdk.path, ['build-tools', '36.1.0', 'apksigner']),
      );
    });

    test('on Windows it is the jar, never the .bat beside it', () {
      install('36.1.0', ['apksigner.bat']);
      install('36.0.0', ['apksigner.bat']);
      install('36.0.0', ['lib', 'apksigner.jar']);
      expect(
        findApksigner(
          sdk: SdkTools(environment: {'ANDROID_HOME': sdk.path}),
          windows: true,
        ),
        joinPath(sdk.path, ['build-tools', '36.0.0', 'lib', 'apksigner.jar']),
      );
    });

    test('skips a version without apksigner, and none is null', () {
      install('36.1.0', ['aapt']);
      expect(
        findApksigner(
          sdk: SdkTools(environment: {'ANDROID_HOME': sdk.path}),
          windows: false,
        ),
        isNull,
      );
      install('36.0.0', ['apksigner']);
      expect(
        findApksigner(
          sdk: SdkTools(environment: {'ANDROID_HOME': sdk.path}),
          windows: false,
        ),
        joinPath(sdk.path, ['build-tools', '36.0.0', 'apksigner']),
      );
    });
  });

  group('findJava', () {
    final javaHome = joinPath('/jdk', ['bin', 'java.exe']);
    final onPath = joinPath('/Program Files/Java/bin', ['java.exe']);

    test("JAVA_HOME's java.exe comes first", () {
      expect(
        findJava(
          environment: {'JAVA_HOME': '/jdk', 'PATH': '/Program Files/Java/bin'},
          exists: {javaHome, onPath}.contains,
        ),
        javaHome,
      );
    });

    test('a JAVA_HOME without java.exe falls back to PATH', () {
      expect(
        findJava(
          environment: {
            'JAVA_HOME': '/jdk',
            'Path': r'/x;"/Program Files/Java/bin";',
          },
          exists: {onPath}.contains,
        ),
        onPath,
      );
    });

    test('none anywhere is null', () {
      expect(
        findJava(environment: {'PATH': '/x;/y'}, exists: (_) => false),
        isNull,
      );
    });
  });

  group('apksignerCommand', () {
    const jar = r'C:\Android Sdk\build-tools\36.1.0\lib\apksigner.jar';
    const apk = r'C:\my builds\app-release.apk';

    test('on Windows it is java -jar, a direct process, no cmd', () {
      final java = joinPath('/jdk', ['bin', 'java.exe']);
      final (executable, arguments) = apksignerCommand(
        jar,
        apk,
        windows: true,
        environment: {'JAVA_HOME': '/jdk'},
        exists: {java}.contains,
      )!;
      expect(executable, java);
      expect(arguments, ['-jar', jar, 'verify', '--print-certs', apk]);
    });

    test('on Windows without Java there is no command', () {
      expect(
        apksignerCommand(
          jar,
          apk,
          windows: true,
          environment: const {},
          exists: (_) => false,
        ),
        isNull,
      );
    });

    test('elsewhere the script runs directly', () {
      final (executable, arguments) = apksignerCommand(
        '/sdk/apksigner',
        'a.apk',
        windows: false,
        environment: const {},
        exists: (_) => false,
      )!;
      expect(executable, '/sdk/apksigner');
      expect(arguments, ['verify', '--print-certs', 'a.apk']);
    });
  });

  group('parseSignerDigests', () {
    test('reads the SHA-256 line through the WARNING noise', () {
      expect(parseSignerDigests(_printCerts(releaseCertificateSha256)), [
        releaseCertificateSha256,
      ]);
    });

    test('lower-cases, and finds nothing without a digest line', () {
      expect(
        parseSignerDigests(
          'Signer #1 certificate SHA-256 digest: '
          '${releaseCertificateSha256.toUpperCase()}\r\n',
        ),
        [releaseCertificateSha256],
      );
      expect(
        parseSignerDigests('WARNING: x\nSigner #1 certificate DN: y'),
        isEmpty,
      );
    });
  });

  group('judgeApksigner', () {
    test('the release digest is verified', () {
      final verdict = judgeApksigner(
        exitCode: 0,
        output: _printCerts(releaseCertificateSha256),
      );
      expect(verdict.check, SignatureCheck.verified);
      expect(signatureFailure(verdict), isNull);
      expect(signatureSummary(verdict), contains('3cd3b615'));
    });

    test('another digest is a mismatch that names it', () {
      final verdict = judgeApksigner(exitCode: 0, output: _printCerts(_other));
      expect(verdict.check, SignatureCheck.mismatch);
      expect(verdict.digest, _other);
      expect(
        signatureFailure(verdict),
        allOf(contains(_other), contains('would not install over the app')),
      );
    });

    test('no digest line, or DOES NOT VERIFY, fails the build', () {
      final silent = judgeApksigner(exitCode: 0, output: 'WARNING: x');
      expect(silent.check, SignatureCheck.failed);
      expect(signatureFailure(silent), contains('no certificate digest'));
      final refused = judgeApksigner(
        exitCode: 1,
        output: 'DOES NOT VERIFY\nERROR: Missing META-INF/MANIFEST.MF',
      );
      expect(refused.check, SignatureCheck.failed);
      expect(signatureFailure(refused), contains('DOES NOT VERIFY'));
    });

    test('no Java is not runnable: a warning, not a failure', () {
      final verdict = judgeApksigner(
        exitCode: 1,
        output:
            '\nERROR: JAVA_HOME is not set and no \'java\' command could be '
            'found in your PATH.\n',
      );
      expect(verdict.check, SignatureCheck.notRunnable);
      expect(signatureFailure(verdict), isNull);
      expect(signatureSummary(verdict), startsWith('Signature: not verified'));
    });

    test("cmd's not-recognized line is a verdict now, not a missing Java", () {
      final verdict = judgeApksigner(
        exitCode: 1,
        output:
            "'C:\\Program' is not recognized as an internal or external "
            'command',
      );
      expect(verdict.check, SignatureCheck.failed);
    });
  });

  test('a debug-signed build says so and checks nothing', () {
    expect(signatureSummary(null), contains('debug-signed'));
  });

  group('verifyApkSignature', () {
    test('runs verify --print-certs and judges the answer', () async {
      final runner = FakeProcessRunner(
        defaultOutcome: RunOutcome(
          0,
          _printCerts(releaseCertificateSha256),
          '',
        ),
      );
      final verdict = await verifyApkSignature(
        apksigner: '/sdk/apksigner',
        apk: 'app-release.apk',
        runner: runner,
        windows: false,
      );
      expect(verdict.check, SignatureCheck.verified);
      expect(
        runner.lines.single,
        '/sdk/apksigner verify --print-certs app-release.apk',
      );
    });

    test('on Windows it runs the jar under the Java it found', () async {
      final java = joinPath('/jdk', ['bin', 'java.exe']);
      final runner = FakeProcessRunner(
        defaultOutcome: RunOutcome(
          0,
          _printCerts(releaseCertificateSha256),
          '',
        ),
      );
      final verdict = await verifyApkSignature(
        apksigner: 'apksigner.jar',
        apk: 'a.apk',
        runner: runner,
        windows: true,
        environment: {'JAVA_HOME': '/jdk'},
        exists: {java}.contains,
      );
      expect(verdict.check, SignatureCheck.verified);
      expect(
        runner.lines.single,
        '$java -jar apksigner.jar verify '
        '--print-certs a.apk',
      );
    });

    test('no Java on Windows is not runnable, and runs nothing', () async {
      final runner = FakeProcessRunner();
      final verdict = await verifyApkSignature(
        apksigner: 'apksigner.jar',
        apk: 'a.apk',
        runner: runner,
        windows: true,
        environment: const {},
        exists: (_) => false,
      );
      expect(verdict.check, SignatureCheck.notRunnable);
      expect(verdict.detail, noJavaDetail);
      expect(signatureFailure(verdict), isNull);
      expect(runner.calls, isEmpty);
    });

    test('a launch that throws is not runnable', () async {
      final verdict = await verifyApkSignature(
        apksigner: '/missing/apksigner',
        apk: 'a.apk',
        runner: _UnlaunchableRunner(),
        windows: false,
      );
      expect(verdict.check, SignatureCheck.notRunnable);
      expect(verdict.detail, contains('cannot run'));
    });
  });
}

class _UnlaunchableRunner implements ProcessRunner {
  @override
  Future<RunOutcome> run(
    String executable,
    List<String> arguments, {
    Duration timeout = const Duration(seconds: 30),
    bool binary = false,
    String? workingDirectory,
    String? stdin,
  }) async => throw DeviceFailure('cannot run "$executable": not found');
}
