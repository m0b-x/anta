import 'dart:io';

import '../../qa/src/paths.dart';
import 'abi.dart';
import 'build_identity.dart';
import 'errors.dart';
import 'pipeline.dart';

/// The folder under the project root that keeps every release build's
/// symbols, one subfolder per [BuildIdentity.name].
///
/// Outside build/ because `release clean` deletes that, and an obfuscated
/// stack trace from a phone can only be read with its own build's symbols.
/// Nothing prunes it; `release doctor` warns when it grows large.
const String symbolsArchiveDir = 'release-symbols';

/// Where R8 leaves the map from obfuscated to real Java/Kotlin names.
const List<String> mappingPathParts = [
  'build',
  'app',
  'outputs',
  'mapping',
  'release',
  'mapping.txt',
];

const String archivedMappingName = 'mapping.txt.gz';
const String buildInfoName = 'build.txt';

/// The archive size above which `release doctor` asks for a prune by hand.
const int symbolsArchiveWarnBytes = 2 * 1024 * 1024 * 1024;

/// The `--split-debug-info` file names a build for [abi] writes.
///
/// build/debug-info keeps the files of every ABI ever built, so a build
/// archives only its own: an older file of another ABI belongs to another
/// build and would symbolize nothing.
List<String> symbolsFileNames(TargetAbi abi) => [
  for (final target
      in abi == TargetAbi.all
          ? TargetAbi.values.where((a) => a.targetPlatform != null)
          : [abi])
    'app.${target.targetPlatform}.symbols',
];

/// What one build's archive copies, and from where.
class SymbolArchivePlan {
  const SymbolArchivePlan({
    required this.folder,
    required this.symbolFiles,
    required this.mappingFile,
  });

  final String folder;

  /// Absolute paths of the `.symbols` files to copy.
  final List<String> symbolFiles;

  /// R8's mapping.txt, or null when the build left none.
  final String? mappingFile;
}

/// Plans the archive of the build that just ran; a symbols file the build
/// should have written and did not is a [BuildFailure].
SymbolArchivePlan planSymbolArchive({
  required String projectRoot,
  required TargetAbi abi,
  required BuildIdentity identity,
  required bool Function(String path) exists,
}) {
  final debugInfo = debugInfoDir.split('/');
  final symbols = [
    for (final name in symbolsFileNames(abi))
      joinPath(projectRoot, [...debugInfo, name]),
  ];
  final missing = symbols.where((path) => !exists(path)).toList();
  if (missing.isNotEmpty) {
    throw BuildFailure(
      'the build left no ${missing.join(' or ')}, so its stack traces could '
      'not be symbolized',
    );
  }
  final mapping = joinPath(projectRoot, mappingPathParts);
  return SymbolArchivePlan(
    folder: joinPath(projectRoot, [symbolsArchiveDir, identity.name]),
    symbolFiles: symbols,
    mappingFile: exists(mapping) ? mapping : null,
  );
}

/// The `build.txt` an archive folder carries, so a folder says what it was
/// without the APK beside it.
String describeArchivedBuild({
  required BuildIdentity identity,
  required String? buildName,
  required TargetAbi abi,
  required DateTime builtAt,
  required int apkBytes,
  required bool releaseSigned,
}) {
  final megabytes = (apkBytes / (1024 * 1024)).toStringAsFixed(1);
  return [
    'build number: ${identity.buildNumber}',
    if (buildName != null) 'build name: $buildName',
    'commit: ${identity.commit}',
    'uncommitted changes: ${identity.dirty ? 'yes' : 'no'}',
    'abi: ${abi.label}',
    'built: ${builtAt.toUtc().toIso8601String()}',
    'apk size: $apkBytes bytes ($megabytes MB)',
    'signed: ${releaseSigned ? 'release' : 'debug'}',
    '',
  ].join('\n');
}

/// Writes [plan]'s folder afresh, so the same identity built twice keeps
/// only the later build.
Future<void> writeSymbolArchive(
  SymbolArchivePlan plan, {
  required String buildInfo,
}) async {
  final folder = Directory(plan.folder);
  if (folder.existsSync()) folder.deleteSync(recursive: true);
  folder.createSync(recursive: true);
  for (final source in plan.symbolFiles) {
    final name = source.split(RegExp(r'[\\/]')).last;
    File(source).copySync(joinPath(plan.folder, [name]));
  }
  final mapping = plan.mappingFile;
  if (mapping != null) {
    // Streamed: R8's map runs to tens of megabytes of text.
    await File(mapping)
        .openRead()
        .transform(gzip.encoder)
        .pipe(File(joinPath(plan.folder, [archivedMappingName])).openWrite());
  }
  File(joinPath(plan.folder, [buildInfoName])).writeAsStringSync(buildInfo);
}

/// The build number an archive folder's name starts with, or null for a
/// folder the tool did not name.
int? archivedBuildNumber(String folderName) {
  final match = RegExp(r'^(\d+)(?:-|$)').firstMatch(folderName);
  return match == null ? null : int.tryParse(match.group(1)!);
}

/// Newest first: the higher build number, then the later name; folders
/// without a build number go last.
List<String> orderArchivedBuilds(Iterable<String> folderNames) =>
    folderNames.toList()..sort((a, b) {
      final byNumber = (archivedBuildNumber(b) ?? -1).compareTo(
        archivedBuildNumber(a) ?? -1,
      );
      return byNumber != 0 ? byNumber : b.compareTo(a);
    });

/// The archived builds under [projectRoot], newest first.
List<String> listArchivedBuilds(String projectRoot) {
  final root = Directory(joinPath(projectRoot, [symbolsArchiveDir]));
  if (!root.existsSync()) return const [];
  return orderArchivedBuilds(
    root.listSync().whereType<Directory>().map(
      (d) => d.path.split(RegExp(r'[\\/]')).last,
    ),
  );
}

/// Picks the build `release symbolize` reads: [requested] as a folder name
/// or a build number, else the newest of [ordered].
String selectArchivedBuild(List<String> ordered, String? requested) {
  if (ordered.isEmpty) {
    throw UsageFailure(
      'no build is archived under $symbolsArchiveDir/ yet; `release build` '
      'archives one',
    );
  }
  if (requested == null || requested.trim().isEmpty) return ordered.first;
  final wanted = requested.trim();
  if (ordered.contains(wanted)) return wanted;
  final number = int.tryParse(wanted);
  final matches = number == null
      ? const <String>[]
      : ordered.where((name) => archivedBuildNumber(name) == number).toList();
  if (matches.length == 1) return matches.single;
  if (matches.length > 1) {
    throw UsageFailure(
      'build $wanted was archived more than once; pass --build with one of: '
      '${matches.join(', ')}',
    );
  }
  throw UsageFailure(
    'no archived build "$wanted"; `release symbolize --list` shows them',
  );
}

/// Picks the symbols file of one archived build: the one for [abi] (`arm64`,
/// `arm` or `x64`), else the only one the folder holds.
String selectSymbolsFile(List<String> fileNames, String? abi) {
  final symbols = fileNames.where((n) => n.endsWith('.symbols')).toList()
    ..sort();
  if (symbols.isEmpty) {
    throw UsageFailure('this build holds no .symbols file');
  }
  if (abi != null) {
    final target = TargetAbi.parse(abi);
    final name = 'app.${target.targetPlatform}.symbols';
    if (target.targetPlatform == null || !symbols.contains(name)) {
      throw UsageFailure(
        'this build has no symbols for --abi $abi; it holds '
        '${symbols.join(', ')}',
      );
    }
    return name;
  }
  if (symbols.length == 1) return symbols.single;
  throw UsageFailure(
    'this build holds symbols for several ABIs (${symbols.join(', ')}); pass '
    '--abi arm64, arm or x64 for the phone the trace came from',
  );
}

/// How many builds the archive holds and their size on disk.
({int builds, int bytes}) symbolsArchiveUsage(String projectRoot) {
  final root = Directory(joinPath(projectRoot, [symbolsArchiveDir]));
  if (!root.existsSync()) return (builds: 0, bytes: 0);
  var builds = 0;
  var bytes = 0;
  for (final entity in root.listSync()) {
    if (entity is! Directory) continue;
    builds++;
    for (final file in entity.listSync(recursive: true).whereType<File>()) {
      bytes += file.lengthSync();
    }
  }
  return (builds: builds, bytes: bytes);
}
