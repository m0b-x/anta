import 'abi.dart';

/// The two launchers every step goes through.
class Toolchain {
  const Toolchain({required this.flutter, required this.dart});

  final String flutter;
  final String dart;
}

enum StepKind { clean, codegen, codegenWatch, l10n, buildApk, pubGet }

/// One external command of the pipeline.
class Step {
  const Step(this.kind, this.label, this.executable, this.arguments);

  final StepKind kind;
  final String label;
  final String executable;
  final List<String> arguments;

  String get line => [executable, ...arguments].join(' ');
}

class BuildOptions {
  const BuildOptions({
    this.abi = TargetAbi.all,
    this.clean = false,
    this.codegen = true,
    this.allowDebugSigning = false,
    required this.buildNumber,
  });

  final TargetAbi abi;

  /// `flutter clean` first: a cold Gradle and a cold build_runner, roughly
  /// twice the wall-clock of the incremental default.
  final bool clean;

  final bool codegen;

  /// Build even without the release keystore; the APK is then debug-signed and
  /// cannot install over the real app.
  final bool allowDebugSigning;

  /// The APK's versionCode, always stamped: two builds can then be told apart
  /// on the phone, and Gradle refuses the pubspec's own as below
  /// `minBuildNumber`.
  final int buildNumber;

  BuildOptions withAbi(TargetAbi abi) => BuildOptions(
    abi: abi,
    clean: clean,
    codegen: codegen,
    allowDebugSigning: allowDebugSigning,
    buildNumber: buildNumber,
  );
}

/// Where `flutter build apk` leaves the release APK, whatever the ABI set.
const List<String> apkPathParts = [
  'build',
  'app',
  'outputs',
  'flutter-apk',
  'app-release.apk',
];

const String debugInfoDir = 'build/debug-info';

/// The Gradle project property `android/app/build.gradle.kts` reads to allow
/// a debug-signed release. It travels as `flutter build apk -P<name>=true`;
/// the `ORG_GRADLE_PROJECT_` environment route never reaches the Gradle the
/// Flutter tool launches (checked 2026-09-21).
const String allowDebugSigningProperty = 'antaAllowDebugSigning';

Step cleanStep(Toolchain tools) => Step(
  StepKind.clean,
  'Cleaning the previous build',
  tools.flutter,
  const ['clean'],
);

Step codegenStep(Toolchain tools, {bool watch = false}) => Step(
  watch ? StepKind.codegenWatch : StepKind.codegen,
  watch ? 'Watching Drift sources (Ctrl+C to stop)' : 'Generating Drift code',
  tools.dart,
  ['run', 'build_runner', watch ? 'watch' : 'build'],
);

Step l10nStep(Toolchain tools) => Step(
  StepKind.l10n,
  'Generating localizations',
  tools.flutter,
  const ['gen-l10n'],
);

Step pubGetStep(Toolchain tools) => Step(
  StepKind.pubGet,
  'Fetching packages',
  tools.flutter,
  const ['pub', 'get'],
);

/// The APK step's label up to its ABI; [withStaleBuildHint] knows the step by
/// it.
const String buildApkLabel = 'Building the release APK';

/// What a failed incremental APK build is told to try.
///
/// After a plugin's version changes (a `pub upgrade`), Gradle can keep that
/// plugin's module as it was and compile nothing for the new one; the app then
/// fails on `cannot find symbol` in `GeneratedPluginRegistrant.java`
/// (google_sign_in_android 7.2.19 → 7.2.20, 2026-12-06). Only a cold build
/// cures it.
const String staleBuildHint =
    'If a package version changed since the last build, an incremental build '
    'can fail on a stale plugin module: run it again with --clean.';

/// Adds [staleBuildHint] to the failure of an incremental APK step; a cold
/// build, or a step before the APK, fails for another reason.
String withStaleBuildHint(String failure, {required bool clean}) =>
    clean || !failure.startsWith(buildApkLabel)
    ? failure
    : '$failure\n$staleBuildHint';

Step buildApkStep(Toolchain tools, BuildOptions options) => Step(
  StepKind.buildApk,
  '$buildApkLabel (${options.abi.label})',
  tools.flutter,
  [
    'build',
    'apk',
    '--release',
    ...options.abi.buildFlags,
    '--obfuscate',
    '--split-debug-info=$debugInfoDir',
    '--build-number=${options.buildNumber}',
    if (options.allowDebugSigning) '-P$allowDebugSigningProperty=true',
  ],
);

List<Step> planBuild(BuildOptions options, Toolchain tools) => [
  if (options.clean) cleanStep(tools),
  if (options.codegen) codegenStep(tools),
  if (options.codegen) l10nStep(tools),
  buildApkStep(tools, options),
];

List<Step> planGen(Toolchain tools, {required bool watch}) => watch
    ? [codegenStep(tools, watch: true)]
    : [codegenStep(tools), l10nStep(tools)];

List<Step> planClean(Toolchain tools) => [cleanStep(tools), pubGetStep(tools)];
