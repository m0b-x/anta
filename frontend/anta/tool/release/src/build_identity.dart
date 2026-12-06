import '../../qa/src/process_runner.dart';
import 'errors.dart';

/// The first stamp [buildNumberAt] can give: 2026-01-01, 00h UTC.
///
/// `android/app/build.gradle.kts` refuses a release whose versionCode is
/// below it (the pubspec's `+1`), so the two are the same number; a test
/// reads the Gradle file to keep them so.
const int minBuildNumber = 26010100;

/// The last stamp of 2099 (31 December, 23h UTC).
///
/// An override above every future stamp would lock every later build out of
/// the phone, which never installs a lower versionCode over a higher one.
const int maxBuildNumber = 99123123;

/// The commit a build names when git cannot say which one it is.
const String noGitCommit = 'nogit';

String _two(int value) => value.toString().padLeft(2, '0');

/// The versionCode a release built at [time] carries: the UTC hour as
/// `yyMMddHH` (2026-12-06 14:xx UTC is 26120614).
///
/// UTC because the Windows machine and the Mac build the same app and may sit
/// in different zones; a later build then always installs over an earlier
/// one. The hour keeps the number readable and below Android's versionCode
/// ceiling of 2100000000.
int buildNumberAt(DateTime time) {
  final utc = time.toUtc();
  return int.parse(
    '${_two(utc.year % 100)}${_two(utc.month)}${_two(utc.day)}'
    '${_two(utc.hour)}',
  );
}

/// Reads a `--build-number` override, which must be a stamp between
/// [minBuildNumber] and [maxBuildNumber]: Gradle refuses one below, and one
/// above would outrank every later build.
int parseBuildNumber(String value) {
  final parsed = int.tryParse(value.trim());
  if (parsed == null || parsed < minBuildNumber || parsed > maxBuildNumber) {
    throw UsageFailure(
      '--build-number must be a build number, the UTC hour as yyMMddHH '
      '($minBuildNumber to $maxBuildNumber; 2026-12-06 14h UTC is 26120614), '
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
    required this.startedAt,
    required this.commit,
    required this.dirty,
  });

  final int buildNumber;

  /// When the run began: the instant the default build number is taken from.
  final DateTime startedAt;

  /// The short HEAD hash, or [noGitCommit].
  final String commit;

  /// Tracked files differed from HEAD, so the commit alone does not
  /// reproduce the build.
  final bool dirty;

  /// The symbol archive's folder name:
  /// `<buildNumber>-<mmss>-<commit>[-dirty]`, `mmss` the UTC minute and
  /// second the run began.
  ///
  /// The `mmss` gives two builds of one hour a folder each, and makes the
  /// names of one build number sort by time.
  String get name {
    final utc = startedAt.toUtc();
    return '$buildNumber-${_two(utc.minute)}${_two(utc.second)}-$commit'
        '${dirty ? '-dirty' : ''}';
  }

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
  required DateTime startedAt,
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
      startedAt: startedAt,
      commit: noGitCommit,
      dirty: false,
    );
  }
  final diff = await _git(runner, projectRoot, ['diff', '--quiet', 'HEAD']);
  return BuildIdentity(
    buildNumber: buildNumber,
    startedAt: startedAt,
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
