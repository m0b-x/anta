import 'dart:io';

import 'device_select.dart';
import 'errors.dart';
import 'paths.dart';
import 'seed.dart';

/// When `qa pass` puts the suite's fixture back.
enum ReseedMode {
  /// Before every flow, so no flow can see what an earlier one left behind.
  flow,

  /// Once before the first flow: the alerts fixtures are clock-relative and
  /// their flows consume one seed in order.
  suite,

  /// Never; the flows run on whatever the app holds.
  none,
}

/// The layout a suite's flows are written for. The Mac app alone has two; on
/// a phone the key asks for nothing.
enum SuiteLayout {
  mac("the Mac's"),
  phone("the phone's");

  const SuiteLayout(this.words);

  /// How a message names it, before "layout".
  final String words;

  static SuiteLayout of({required bool phoneLayout}) =>
      phoneLayout ? phone : mac;

  bool get isPhone => this == phone;
}

/// A flow directory's `_suite.txt`: what `qa pass` needs to make every
/// flow start from a known state.
class SuiteManifest {
  const SuiteManifest({
    required this.suite,
    this.fixture,
    this.reseed = ReseedMode.flow,
    this.shard = true,
    this.settings = const [],
    this.prelude,
    this.flowCeiling,
    this.layout,
    this.platforms,
    this.flowPlatforms = const {},
  });

  /// The manifest's file name inside a flow directory.
  static const String fileName = '_suite.txt';

  static const List<String> knownKeys = [
    'fixture',
    'reseed',
    'shard',
    'settings',
    'prelude',
    'flow_ceiling',
    'layout',
    'platform',
  ];

  /// The keys that may appear more than once.
  static const Set<String> _repeatable = {'settings', 'platform'};

  final String suite;

  /// The seed fixture, relative to the package root as written.
  final String? fixture;
  final ReseedMode reseed;

  /// Whether `--shard i/n` may split this suite across devices.
  final bool shard;

  /// `--setting key=value` overrides applied with every reseed.
  final List<String> settings;

  /// A step file in the suite directory, run after each reseed.
  final String? prelude;

  /// `flow_ceiling=<seconds>`: how long one flow of this suite may take,
  /// its reseed and prelude included, before `pass` calls it a device
  /// failure; null keeps the harness default.
  final Duration? flowCeiling;

  /// `layout=mac|phone`: what a pass on the Mac app starts it in and checks
  /// it is in; null leaves both to the flag and the environment.
  final SuiteLayout? layout;

  /// `platform=android,ios`: where the suite runs; null is everywhere.
  final Set<DeviceKind>? platforms;

  /// `platform=<flow>: android,ios`: where one flow runs, when that is not
  /// everywhere its suite does.
  final Map<String, Set<DeviceKind>> flowPlatforms;

  /// Why [flow] does not run on [kind] — `runs on android, ios only` — or
  /// null when it does.
  String? skipReason(String flow, DeviceKind kind) {
    final on = flowPlatforms[flow];
    return on == null || on.contains(kind) ? null : _runsOnly(on);
  }

  /// The same for the suite as a whole.
  String? refusal(DeviceKind kind) {
    final on = platforms;
    return on == null || on.contains(kind) ? null : _runsOnly(on);
  }

  static String _runsOnly(Set<DeviceKind> on) =>
      'runs on ${on.map((kind) => kind.label).join(', ')} only';

  static Set<DeviceKind> _parsePlatforms(String value, String where) => {
    for (final word in value.split(','))
      DeviceKind.values.where((k) => k.label == word.trim()).firstOrNull ??
          (throw UsageFailure(
            '$where: platform takes '
            '${DeviceKind.values.map((k) => k.label).join(', ')}, or '
            '<flow>: and those (got "$value")',
          )),
  };

  /// Parses `key=value` lines; `#` starts a comment line. Every key but
  /// `settings` and `platform` may appear once, and an unknown key is refused
  /// so a typo cannot silently fall back to a default.
  factory SuiteManifest.parse(String text, {required String suite}) {
    String? fixture;
    ReseedMode? reseed;
    bool? shard;
    String? prelude;
    Duration? flowCeiling;
    SuiteLayout? layout;
    Set<DeviceKind>? platforms;
    final flowPlatforms = <String, Set<DeviceKind>>{};
    final settings = <String>[];
    final seen = <String>{};
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final where = '$fileName of "$suite", line ${i + 1}';
      final eq = line.indexOf('=');
      if (eq <= 0) {
        throw UsageFailure('$where: expected key=value, got "$line"');
      }
      final key = line.substring(0, eq).trim();
      final value = line.substring(eq + 1).trim();
      if (!knownKeys.contains(key)) {
        throw UsageFailure(
          '$where: unknown key "$key" (known: ${knownKeys.join(', ')})',
        );
      }
      if (!_repeatable.contains(key) && !seen.add(key)) {
        throw UsageFailure('$where: "$key" is set twice');
      }
      if (value.isEmpty) {
        throw UsageFailure('$where: "$key" has no value');
      }
      switch (key) {
        case 'fixture':
          fixture = value;
        case 'reseed':
          reseed =
              ReseedMode.values.where((m) => m.name == value).firstOrNull ??
              (throw UsageFailure(
                '$where: reseed must be flow, suite or none (got "$value")',
              ));
        case 'shard':
          shard = switch (value) {
            'yes' => true,
            'no' => false,
            _ => throw UsageFailure(
              '$where: shard must be yes or no (got "$value")',
            ),
          };
        case 'settings':
          try {
            parseSettingOverride(value);
          } on UsageFailure catch (e) {
            throw UsageFailure('$where: ${e.message}');
          }
          settings.add(value);
        case 'prelude':
          prelude = value;
        case 'flow_ceiling':
          flowCeiling =
              parseCeilingSeconds(value) ??
              (throw UsageFailure(
                '$where: flow_ceiling takes a number of seconds above 0 '
                '(got "$value")',
              ));
        case 'layout':
          layout =
              SuiteLayout.values.where((l) => l.name == value).firstOrNull ??
              (throw UsageFailure(
                '$where: layout must be mac or phone (got "$value")',
              ));
        case 'platform':
          final colon = value.indexOf(':');
          final flow = colon < 0
              ? null
              : flowNameOf(value.substring(0, colon).trim());
          final on = _parsePlatforms(value.substring(colon + 1), where);
          if (flow == null ? platforms != null : flowPlatforms[flow] != null) {
            throw UsageFailure(
              '$where: "platform" is set twice for ${flow ?? 'the suite'}',
            );
          }
          if (flow == null) {
            platforms = on;
          } else {
            flowPlatforms[flow] = on;
          }
      }
    }
    return SuiteManifest(
      suite: suite,
      fixture: fixture,
      reseed: reseed ?? ReseedMode.flow,
      shard: shard ?? true,
      settings: settings,
      prelude: prelude,
      flowCeiling: flowCeiling,
      layout: layout,
      platforms: platforms,
      flowPlatforms: flowPlatforms,
    );
  }

  /// Reads `tool/qa/flows/<suite>/_suite.txt`.
  static SuiteManifest load(String flowsDir, String suite) {
    final file = File(joinPath(flowsDir, [suite, fileName]));
    if (!file.existsSync()) {
      throw UsageFailure(
        'no $fileName in ${joinPath(flowsDir, [suite])} — `qa pass` needs one '
        '(fixture=…, reseed=flow|suite|none, shard=yes|no); `qa flows $suite` '
        'runs the directory without it',
      );
    }
    return SuiteManifest.parse(file.readAsStringSync(), suite: suite);
  }
}

/// Why a pass of flows written for [needed] cannot run on the Mac app as it
/// is now, or null when it can: [macLayout] is what its agent says it draws.
/// Its flows would fail one by one on controls that are not there, each
/// looking like a fault of the app.
String? layoutMismatch({required SuiteLayout needed, required bool? macLayout}) {
  if (macLayout == null) {
    return 'the running build does not say which layout it draws — '
        '`qa run -d macos` builds one that does';
  }
  final inForce = SuiteLayout.of(phoneLayout: !macLayout);
  if (inForce == needed) return null;
  return 'the app is in ${inForce.words} layout and these flows need '
      '${needed.words} — `qa relaunch --${needed.isPhone ? '' : 'no-'}'
      'phone-layout -d macos`';
}

/// `360` or `2.5` as a ceiling, or null for anything that is not a number
/// of seconds above 0. A fraction is allowed so a test, or a live showing
/// of the ceiling, need not wait whole seconds.
Duration? parseCeilingSeconds(String raw) {
  final seconds = double.tryParse(raw.trim());
  if (seconds == null || !seconds.isFinite || seconds <= 0) return null;
  return Duration(milliseconds: (seconds * 1000).round());
}

/// A file in a flow directory whose name starts with `_` is the suite's
/// own (its manifest, its prelude), never a flow.
bool isFlowFileName(String name) =>
    name.endsWith('.txt') && !name.startsWith('_');

/// A flow's name: its file name without `.txt`.
String flowNameOf(String fileName) => fileName.endsWith('.txt')
    ? fileName.substring(0, fileName.length - 4)
    : fileName;

/// Parses `--shard i/n` into its 1-based index and count.
(int, int) parseShard(String raw) {
  final match = RegExp(r'^(\d+)/(\d+)$').firstMatch(raw.trim());
  // tryParse: a digit run past 64 bits is a typo to refuse, not a crash.
  final index = match == null ? null : int.tryParse(match.group(1)!);
  final count = match == null ? null : int.tryParse(match.group(2)!);
  if (index == null ||
      count == null ||
      count < 1 ||
      index < 1 ||
      index > count) {
    throw UsageFailure(
      '--shard takes i/n with 1 <= i <= n (got "$raw"), e.g. --shard 2/3',
    );
  }
  return (index, count);
}

/// The flows shard [index] of [count] runs: every one whose 0-based
/// position modulo [count] is `index - 1`, so shards interleave and each
/// gets a spread of short and long flows rather than one block.
List<T> shardOf<T>(List<T> flows, int index, int count) => [
  for (var i = 0; i < flows.length; i++)
    if (i % count == index - 1) flows[i],
];

/// Picks the flows a pass runs out of [available] (flow names, any order):
/// all of them, or those [wanted] names, sorted by name, then the shard.
List<String> selectFlows(
  List<String> available, {
  required SuiteManifest manifest,
  List<String> wanted = const [],
  (int, int)? shard,
}) {
  final sorted = [...available]..sort();
  var picked = sorted;
  if (wanted.isNotEmpty) {
    final names = wanted.map(flowNameOf).toSet();
    final unknown = names.where((n) => !sorted.contains(n)).toList();
    if (unknown.isNotEmpty) {
      throw UsageFailure(
        'no flow ${unknown.map((n) => '"$n"').join(', ')} in "${manifest.suite}" '
        '(have: ${sorted.join(', ')})',
      );
    }
    picked = sorted.where(names.contains).toList();
  }
  if (shard != null) {
    final (index, count) = shard;
    if (count > 1 && !manifest.shard) {
      throw UsageFailure(
        '"${manifest.suite}" says shard=no in its ${SuiteManifest.fileName} — '
        'its flows share one seed in order, so it runs whole on one device',
      );
    }
    picked = shardOf(picked, index, count);
  }
  return picked;
}
