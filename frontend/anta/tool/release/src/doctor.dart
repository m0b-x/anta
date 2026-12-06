import '../../qa/src/adb.dart';
import '../../qa/src/doctor.dart';
import 'apksigner.dart';
import 'gradle_daemons.dart';
import 'signing.dart';
import 'symbols_archive.dart';

export '../../qa/src/doctor.dart' show CheckResult, CheckStatus, anyFailed;

/// A launcher the pipeline needs was located.
CheckResult checkTool(String name, String? path, {required String fix}) =>
    path == null
    ? CheckResult(
        name: name,
        status: CheckStatus.fail,
        detail: 'not found',
        fix: fix,
      )
    : CheckResult.ok(name, path);

/// A release build would be signed with the release keystore.
CheckResult checkSigning(SigningStatus status) => status.ready
    ? CheckResult.ok('signing', status.describe())
    : CheckResult(
        name: 'signing',
        status: CheckStatus.fail,
        detail: status.describe(),
        fix: signingRemedy,
      );

/// The gitignored Firebase files are in place.
CheckResult checkFirebaseConfig(List<String> missing) => missing.isEmpty
    ? const CheckResult.ok(
        'firebase config',
        'google-services.json and firebase_options.dart present',
      )
    : CheckResult(
        name: 'firebase config',
        status: CheckStatus.fail,
        detail: 'missing ${missing.join(', ')}',
        fix:
            'run `flutterfire configure --platforms=android,ios` (the files '
            'are gitignored), or copy them from another checkout',
      );

/// No Gradle daemon of another version is sitting on build/.
CheckResult checkGradleDaemons({
  required String? wrapperVersion,
  required List<GradleDaemon> daemons,
}) {
  final stale = staleDaemons(daemons, keepVersion: wrapperVersion);
  final version = wrapperVersion ?? '?';
  if (stale.isEmpty) {
    return CheckResult.ok(
      'gradle daemons',
      daemons.isEmpty
          ? 'none running (wrapper is Gradle $version)'
          : '${daemons.length} running, all Gradle $version',
    );
  }
  return CheckResult(
    name: 'gradle daemons',
    status: CheckStatus.warn,
    detail:
        '${stale.length} of ${daemons.length} serve another Gradle than '
        "the wrapper's $version (pid ${stale.map((d) => d.pid).join(', ')}); "
        'they keep build/ files open and make the next R8 pass fail',
    fix: '`release doctor --fix` stops them (`release build` does so too)',
  );
}

/// Something is attached for `release install`; a warning only, since
/// `release build` needs no device.
CheckResult checkInstallTarget(List<AdbDevice> devices) {
  final usable = devices.where((d) => d.usable).toList();
  if (usable.isNotEmpty) {
    return CheckResult.ok(
      'device',
      usable
          .map((d) => '${d.serial}${d.model == null ? '' : ' (${d.model})'}')
          .join(', '),
    );
  }
  return CheckResult(
    name: 'device',
    status: CheckStatus.warn,
    detail: devices.isEmpty
        ? 'nothing attached'
        : devices.map((d) => '${d.serial} ${d.state}').join(', '),
    fix:
        'only `release install` needs one: plug the phone in with USB '
        'debugging on',
  );
}

/// apksigner is there for the signature check after a build, and on Windows
/// a Java to run its jar ([java], from [findJava]); a warning only, since the
/// build still succeeds unverified.
CheckResult checkApksigner(String? path, {bool windows = false, String? java}) {
  if (path == null) {
    return const CheckResult(
      name: 'apksigner',
      status: CheckStatus.warn,
      detail: 'not found under the Android SDK build-tools',
      fix:
          'install a build-tools package with the SDK Manager; without it '
          "a build's signature is not verified",
    );
  }
  if (!windows) return CheckResult.ok('apksigner', path);
  if (java == null) {
    return CheckResult(
      name: 'apksigner',
      status: CheckStatus.warn,
      detail: '$path, but $noJavaDetail',
      fix:
          'install a JDK and set JAVA_HOME to it, or put its bin directory '
          "on PATH; without it a build's signature is not verified",
    );
  }
  return CheckResult.ok('apksigner', '$path, run by $java');
}

/// The symbols archive has not grown past [symbolsArchiveWarnBytes]; nothing
/// prunes it, so the owner does it by hand.
CheckResult checkSymbolsArchive({
  required int builds,
  required int bytes,
  required String folder,
}) {
  final megabytes = (bytes / (1024 * 1024)).toStringAsFixed(1);
  final detail = '$builds build${builds == 1 ? '' : 's'}, $megabytes MB';
  if (bytes <= symbolsArchiveWarnBytes) {
    return CheckResult.ok('symbols archive', detail);
  }
  return CheckResult(
    name: 'symbols archive',
    status: CheckStatus.warn,
    detail: '$detail in $folder',
    fix:
        'delete the folders of builds no phone runs any more from $folder '
        'by hand; their stack traces can then no longer be symbolized',
  );
}

/// No Explorer window is parked inside build/ (Windows only).
CheckResult checkExplorerWindows(int count) => count == 0
    ? const CheckResult.ok('explorer windows', 'none under build\\')
    : CheckResult(
        name: 'explorer windows',
        status: CheckStatus.warn,
        detail:
            '$count open under build\\, which stops `flutter clean` from '
            'removing it',
        fix: 'close them, or let `release build --clean` do it',
      );
