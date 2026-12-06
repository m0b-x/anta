import 'package:flutter_test/flutter_test.dart';

import '../../tool/release/src/abi.dart';
import '../../tool/release/src/pipeline.dart';

const Toolchain _tools = Toolchain(flutter: 'flutter', dart: 'dart');

void main() {
  test('the default build is incremental: codegen, l10n, then the APK', () {
    final steps = planBuild(const BuildOptions(buildNumber: 26120614), _tools);
    expect(steps.map((s) => s.kind), [
      StepKind.codegen,
      StepKind.l10n,
      StepKind.buildApk,
    ]);
    expect(
      steps.last.line,
      'flutter build apk --release --obfuscate '
      '--split-debug-info=build/debug-info --build-number=26120614',
    );
  });

  test('a debug-signed build is stamped too, before the -P property', () {
    final step = planBuild(
      const BuildOptions(allowDebugSigning: true, buildNumber: 26120614),
      _tools,
    ).last;
    expect(
      step.arguments,
      containsAllInOrder([
        '--build-number=26120614',
        '-PantaAllowDebugSigning=true',
      ]),
    );
  });

  test('--clean puts flutter clean first, before code generation', () {
    expect(
      planBuild(
        const BuildOptions(clean: true, buildNumber: 26120614),
        _tools,
      ).map((s) => s.kind),
      [StepKind.clean, StepKind.codegen, StepKind.l10n, StepKind.buildApk],
    );
  });

  test('--no-gen leaves only the APK build', () {
    expect(
      planBuild(
        const BuildOptions(codegen: false, buildNumber: 26120614),
        _tools,
      ).map((s) => s.kind),
      [StepKind.buildApk],
    );
  });

  test('a narrowed ABI passes --target-platform', () {
    final step = planBuild(
      const BuildOptions(abi: TargetAbi.arm64, buildNumber: 26120614),
      _tools,
    ).last;
    expect(
      step.arguments,
      containsAllInOrder(['--target-platform', 'android-arm64']),
    );
    expect(step.label, contains('arm64-v8a'));
  });

  test('--allow-debug-signing reaches Gradle as a -P project property', () {
    final step = planBuild(
      const BuildOptions(allowDebugSigning: true, buildNumber: 26120614),
      _tools,
    ).last;
    expect(step.arguments.last, '-PantaAllowDebugSigning=true');
    expect(
      step.arguments,
      isNot(contains('ORG_GRADLE_PROJECT_antaAllowDebugSigning')),
    );
  });

  test('build_runner runs without the flag 2.15 removed', () {
    expect(codegenStep(_tools).line, 'dart run build_runner build');
    expect(
      codegenStep(_tools, watch: true).line,
      'dart run build_runner watch',
    );
  });

  test('gen --watch is build_runner watch alone', () {
    expect(planGen(_tools, watch: true).map((s) => s.kind), [
      StepKind.codegenWatch,
    ]);
    expect(planGen(_tools, watch: false).map((s) => s.kind), [
      StepKind.codegen,
      StepKind.l10n,
    ]);
  });

  test('clean is flutter clean then pub get', () {
    expect(planClean(_tools).map((s) => s.kind), [
      StepKind.clean,
      StepKind.pubGet,
    ]);
  });

  test('withAbi keeps the other options', () {
    final options = const BuildOptions(
      clean: true,
      codegen: false,
      allowDebugSigning: true,
      buildNumber: 26120614,
    ).withAbi(TargetAbi.x64);
    expect(options.abi, TargetAbi.x64);
    expect(options.clean, isTrue);
    expect(options.codegen, isFalse);
    expect(options.allowDebugSigning, isTrue);
    expect(options.buildNumber, 26120614);
  });

  group('the stale-module hint', () {
    final apkFailure =
        '${buildApkStep(_tools, const BuildOptions(buildNumber: 26120614)).label} '
        'failed (exit 1): flutter build apk';

    test('a failed incremental APK build is pointed at --clean', () {
      expect(
        withStaleBuildHint(apkFailure, clean: false),
        '$apkFailure\n$staleBuildHint',
      );
      expect(staleBuildHint, contains('--clean'));
    });

    test('a cold build that fails has nothing left to clean', () {
      expect(withStaleBuildHint(apkFailure, clean: true), apkFailure);
    });

    test('a failure before the APK step is left as it is', () {
      const codegenFailure = 'Generating Drift code failed (exit 1): dart run';
      expect(withStaleBuildHint(codegenFailure, clean: false), codegenFailure);
    });
  });
}
