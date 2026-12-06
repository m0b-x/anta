import 'dart:io';

import '../../qa/src/adb.dart';
import '../../qa/src/paths.dart';
import '../../qa/src/process_runner.dart';
import 'errors.dart';
import 'signing.dart';

/// Orders build-tools folder names by version, highest first, comparing each
/// dotted part as a number (`36.1.0` > `36.0.0` > `9.9.9`); names that are
/// not versions are dropped.
List<String> orderBuildToolsVersions(Iterable<String> names) {
  final versions = {for (final name in names) name: ?_versionParts(name)};
  return versions.keys.toList()..sort((a, b) {
    final left = versions[a]!;
    final right = versions[b]!;
    for (var i = 0; i < left.length || i < right.length; i++) {
      final l = i < left.length ? left[i] : 0;
      final r = i < right.length ? right[i] : 0;
      if (l != r) return r.compareTo(l);
    }
    // `36.0.0` before a `36.0.0-rc1` beside it.
    return a.length.compareTo(b.length);
  });
}

List<int>? _versionParts(String name) {
  final match = RegExp(r'^(\d+(?:\.\d+)*)').firstMatch(name);
  return match?.group(1)!.split('.').map(int.parse).toList();
}

/// apksigner from the highest build-tools of the first SDK that has one, or
/// null.
String? findApksigner({
  SdkTools? sdk,
  List<String> Function(String directory)? listDirectories,
  bool Function(String path)? exists,
  bool? windows,
}) {
  final onWindows = windows ?? Platform.isWindows;
  final list = listDirectories ?? _subdirectories;
  final check = exists ?? (path) => File(path).existsSync();
  final fileName = onWindows ? 'apksigner.bat' : 'apksigner';
  for (final root in (sdk ?? SdkTools()).sdkRoots()) {
    final buildTools = joinPath(root, ['build-tools']);
    for (final version in orderBuildToolsVersions(list(buildTools))) {
      final candidate = joinPath(buildTools, [version, fileName]);
      if (check(candidate)) return candidate;
    }
  }
  return null;
}

List<String> _subdirectories(String path) {
  final directory = Directory(path);
  if (!directory.existsSync()) return const [];
  return [
    for (final entity in directory.listSync())
      if (entity is Directory) entity.path.split(RegExp(r'[\\/]')).last,
  ];
}

/// The process that runs `apksigner verify --print-certs` on [apk].
///
/// On Windows apksigner is a `.bat`, which goes through `cmd /c` the way
/// `Host.runStreaming` starts `flutter.bat`.
(String, List<String>) apksignerCommand(
  String apksigner,
  String apk, {
  bool? windows,
}) {
  final arguments = ['verify', '--print-certs', apk];
  final viaCmd =
      (windows ?? Platform.isWindows) &&
      apksigner.toLowerCase().endsWith('.bat');
  return viaCmd
      ? ('cmd.exe', ['/c', apksigner, ...arguments])
      : (apksigner, arguments);
}

/// The SHA-256 certificate digests apksigner printed, signer by signer,
/// lower-cased; its `WARNING:` lines are ignored.
List<String> parseSignerDigests(String output) => [
  for (final match in RegExp(
    r'^Signer #\d+ certificate SHA-256 digest:\s*([0-9a-fA-F]{64})\s*$',
    multiLine: true,
  ).allMatches(output))
    match.group(1)!.toLowerCase(),
];

enum SignatureCheck {
  /// Signed with the installed app's certificate.
  verified,

  /// Signed, but with another certificate: the phone would refuse it.
  mismatch,

  /// apksigner ran and rejected the APK, or printed no certificate.
  failed,

  /// apksigner could not run (no build-tools, no Java); nothing is known.
  notRunnable,
}

class SignatureVerdict {
  const SignatureVerdict(this.check, {this.digest, this.detail = ''});

  final SignatureCheck check;

  /// The first signer's digest, when apksigner printed one.
  final String? digest;

  /// What went wrong, for [SignatureCheck.failed] and
  /// [SignatureCheck.notRunnable].
  final String detail;
}

/// Reads apksigner's answer for an APK meant to carry [expected].
///
/// A missing or unusable Java is told apart from a verdict, so a machine
/// without one still builds; any other failure is a verdict on the APK.
SignatureVerdict judgeApksigner({
  required int exitCode,
  required String output,
  String expected = releaseCertificateSha256,
}) {
  final text = output.trim();
  if (exitCode != 0) {
    final cannotRun =
        text.contains('JAVA_HOME') ||
        text.contains('UnsupportedClassVersionError') ||
        text.contains('is not recognized as an internal or external command') ||
        text.contains('Unable to locate a Java Runtime') ||
        text.contains('java: command not found');
    return SignatureVerdict(
      cannotRun ? SignatureCheck.notRunnable : SignatureCheck.failed,
      detail: _firstMeaningfulLine(text) ?? 'apksigner exited $exitCode',
    );
  }
  final digests = parseSignerDigests(output);
  if (digests.isEmpty) {
    return const SignatureVerdict(
      SignatureCheck.failed,
      detail: 'apksigner printed no certificate digest',
    );
  }
  return SignatureVerdict(
    digests.first == expected.toLowerCase()
        ? SignatureCheck.verified
        : SignatureCheck.mismatch,
    digest: digests.first,
  );
}

/// Why the build must stop for [verdict], or null when it may go on.
String? signatureFailure(SignatureVerdict verdict) => switch (verdict.check) {
  SignatureCheck.mismatch =>
    'the APK is signed with certificate SHA-256 ${verdict.digest}, not the '
        "installed app's $releaseCertificateSha256, so it would not install "
        'over the app: the keystore on this machine is not the one that '
        'built it. $signingRemedy',
  SignatureCheck.failed =>
    "apksigner did not verify the APK's signature (${verdict.detail}), so "
        'it would not install over the app',
  SignatureCheck.verified || SignatureCheck.notRunnable => null,
};

/// The build summary's signature line; a null [verdict] is a build that was
/// debug-signed on purpose, so nothing was checked.
String signatureSummary(SignatureVerdict? verdict) => switch (verdict?.check) {
  null =>
    'Signature: debug-signed (--allow-debug-signing); it will not install '
        'over the real app',
  SignatureCheck.verified =>
    'Signature: verified, the release certificate '
        '(${verdict!.digest!.substring(0, 8)}...)',
  SignatureCheck.notRunnable => 'Signature: not verified (${verdict!.detail})',
  SignatureCheck.mismatch || SignatureCheck.failed =>
    'Signature: refused (${verdict!.digest ?? verdict.detail})',
};

String? _firstMeaningfulLine(String text) {
  for (final line in text.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isNotEmpty && !trimmed.startsWith('WARNING:')) return trimmed;
  }
  return null;
}

/// Runs apksigner on [apk] and judges its answer; a launch that fails is
/// [SignatureCheck.notRunnable].
Future<SignatureVerdict> verifyApkSignature({
  required String apksigner,
  required String apk,
  required ProcessRunner runner,
}) async {
  final (executable, arguments) = apksignerCommand(apksigner, apk);
  final RunOutcome outcome;
  try {
    outcome = await runner.run(
      executable,
      arguments,
      timeout: const Duration(minutes: 2),
    );
  } on QaException catch (e) {
    return SignatureVerdict(SignatureCheck.notRunnable, detail: e.message);
  }
  return judgeApksigner(exitCode: outcome.exitCode, output: outcome.combined);
}
