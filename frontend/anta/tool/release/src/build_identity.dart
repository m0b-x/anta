import '../../qa/src/process_runner.dart';
import 'errors.dart';

/// Android's ceiling for a versionCode.
const int maxBuildNumber = 2100000000;

/// The commit a build names when git cannot say which one it is.
const String noGitCommit = 'nogit';

/// The versionCode a release built at [time] carries: the UTC hour as
/// `yyMMddHH` (2026-12-06 14:xx UTC is 26120614).
///
/// UTC because the Windows machine and the Mac build the same app and may sit
/// in different zones; a later build then always installs over an earlier
/// one. The hour keeps the number readable and far below [maxBuildNumber].
int buildNumberAt(DateTime time) {
  final utc = time.toUtc();
  String two(int value) => value.toString().padLeft(2, '0');
  return int.parse(
    '${two(utc.year % 100)}${two(utc.month)}${two(utc.day)}${two(utc.hour)}',
  );
}

/// Reads a `--build-number` override, which must be a versionCode Android
/// accepts.
int parseBuildNumber(String value) {
  final parsed = int.tryParse(value.trim());
  if (parsed == null || parsed < 1 || parsed > maxBuildNumber) {
    throw UsageFailure(
      '--build-number must be a whole number from 1 to $maxBuildNumber, '
      'not "$value"',
    );
  }
  return parsed;
}

/// The pubspec's build name (`version: 1.0.0+1` gives `1.0.0`), or null when
/// it has none.
String? pubspecBuildName(String pubspecText) {
  final match = RegExp(
    r'^version:\s*([^\s+#]+)',
    multiLine: true,
  ).firstMatch(pubspecText);
  return match?.group(1);
}

/// What one release build was: its versionCode and the source it came from.
class BuildIdentity {
  const BuildIdentity({
    required this.buildNumber,
    required this.commit,
    required this.dirty,
  });

  final int buildNumber;

  /// The short HEAD hash, or [noGitCommit].
  final String commit;

  /// Tracked files differed from HEAD, so the commit alone does not
  /// reproduce the build.
  final bool dirty;

  /// The symbol archive's folder name: `<buildNumber>-<commit>[-dirty]`.
  String get name => '$buildNumber-$commit${dirty ? '-dirty' : ''}';

  String describe() =>
      'Build $buildNumber, commit $commit'
      '${dirty ? ' (uncommitted changes)' : ''}';
}

/// Asks git which commit [projectRoot] is on and whether tracked files
/// differ from it; a machine or folder without git still builds, as
/// [noGitCommit].
///
/// Dirty is `git diff --quiet HEAD`, never `git status --porcelain`: on the
/// Windows machine porcelain lists a generated file whose only difference is
/// its line endings, and every build would read as dirty.
Future<BuildIdentity> readBuildIdentity({
  required int buildNumber,
  required ProcessRunner runner,
  required String projectRoot,
}) async {
  final head = await _git(runner, projectRoot, [
    'rev-parse',
    '--short=8',
    'HEAD',
  ]);
  final commit = head != null && head.ok ? head.stdout.trim() : '';
  if (!RegExp(r'^[0-9a-f]+$').hasMatch(commit)) {
    return BuildIdentity(
      buildNumber: buildNumber,
      commit: noGitCommit,
      dirty: false,
    );
  }
  final diff = await _git(runner, projectRoot, ['diff', '--quiet', 'HEAD']);
  return BuildIdentity(
    buildNumber: buildNumber,
    commit: commit,
    dirty: diff?.exitCode == 1,
  );
}

Future<RunOutcome?> _git(
  ProcessRunner runner,
  String projectRoot,
  List<String> arguments,
) async {
  try {
    return await runner.run('git', arguments, workingDirectory: projectRoot);
  } on QaException {
    return null;
  }
}
