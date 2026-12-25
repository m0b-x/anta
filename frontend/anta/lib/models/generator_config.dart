import 'dart:convert';

import 'package:equatable/equatable.dart';

import '../constants/json_keys.dart';
import '../constants/markdown_constants.dart';
import '../constants/settings_keys.dart';
import 'custom_markdown_shortcut.dart';

/// What stands between Before and After on a generated line.
enum GeneratorMiddle { date, number, none }

/// What one step of a date series counts in.
enum GeneratorUnit { days, weeks, months, years }

/// What the Generator remembers between two visits
/// (`docs/bar-generator-roadmap.md` §3.1). The dates of a visit are not part
/// of it: they belong to the moment and live in [GeneratorRequest].
class GeneratorConfig extends Equatable {
  /// Every weekday, which is what no weekday filter looks like.
  static const Set<int> everyWeekday = {
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
    DateTime.saturday,
    DateTime.sunday,
  };

  /// The range a number series may start in. Only the start is held to it: a
  /// series running down still passes zero.
  static const int minNumberStart = 0;
  static const int maxNumberStart = 999999;

  /// No series is longer than the line limit's own ceiling, so neither a
  /// count nor a value's copies mean anything past it.
  static const int maxCount = SettingsKeys.maxGeneratorMaxLines;
  static const int maxRepeatEach = SettingsKeys.maxGeneratorMaxLines;

  /// As many digits as the step's field takes.
  static const int maxStep = 9999;

  /// The tokens are `{c1}` and `{c2}`, as on a shortcut.
  static const int maxCounters = 2;

  /// A sheet never used, and what its Reset returns to.
  static const GeneratorConfig fresh = GeneratorConfig();

  final String beforeText;
  final String afterText;
  final GeneratorMiddle middle;

  /// How many values, not lines: each is written [repeatEach] times. Unused
  /// while a date series runs to [GeneratorRequest.until].
  final int count;

  /// How many lines in a row each value gets.
  final int repeatEach;

  /// How far one value lies from the next, in [unit]s for a date. At least
  /// 1: lines that share a value are [repeatEach]'s job.
  final int step;
  final GeneratorUnit unit;

  /// Whether the values run down from the start instead of up.
  final bool backwards;

  /// The weekdays a date may fall on, as [DateTime.monday] … `sunday`. Read
  /// only while [unit] is days.
  ///
  /// Empty in memory only — a sheet on which no day is chosen yet — where it
  /// plans no date at all; [toJson] writes all seven for it.
  final Set<int> weekdays;

  /// The date's `intl` pattern, or null for the app's own.
  final String? dateFormat;
  final int numberStart;

  /// What stands between two lines.
  final String separator;

  /// Written once in front of the whole series, on a line of its own when
  /// [separator] breaks lines.
  final String beforeSeriesText;

  /// Written once behind the whole series, as [beforeSeriesText] is.
  final String afterSeriesText;

  /// What `{c1}` and `{c2}` count, at most [maxCounters].
  final List<CounterBinding> counters;

  const GeneratorConfig({
    this.beforeText = '',
    this.afterText = '',
    this.middle = GeneratorMiddle.date,
    this.count = 7,
    this.repeatEach = 1,
    this.step = 1,
    this.unit = GeneratorUnit.days,
    this.backwards = false,
    this.weekdays = everyWeekday,
    this.dateFormat,
    this.numberStart = 1,
    this.separator = '\n',
    this.beforeSeriesText = '',
    this.afterSeriesText = '',
    this.counters = const [],
  }) : assert(count >= 1),
       assert(repeatEach >= 1),
       assert(step >= 1),
       assert(numberStart >= minNumberStart && numberStart <= maxNumberStart);

  Map<String, dynamic> toJson() => {
    JsonKeys.beforeText: beforeText,
    JsonKeys.afterText: afterText,
    JsonKeys.generatorMiddle: middle.name,
    JsonKeys.generatorCount: count,
    JsonKeys.generatorRepeatEach: repeatEach,
    JsonKeys.generatorStep: step,
    JsonKeys.generatorUnit: unit.name,
    JsonKeys.generatorBackwards: backwards,
    JsonKeys.generatorWeekdays:
        (weekdays.isEmpty ? everyWeekday : weekdays).toList()..sort(),
    if (dateFormat != null) JsonKeys.dateFormat: dateFormat,
    JsonKeys.generatorNumberStart: numberStart,
    JsonKeys.generatorSeparator: separator,
    JsonKeys.generatorBeforeSeriesText: beforeSeriesText,
    JsonKeys.generatorAfterSeriesText: afterSeriesText,
    JsonKeys.counters: counters.map((c) => c.toJson()).toList(),
  };

  /// Reads field by field, a missing, unknown or out-of-range one as its
  /// default, so a blob written by a newer build still opens the sheet.
  factory GeneratorConfig.fromJson(Map<String, dynamic> json) {
    T read<T>(String key, T fallback) {
      final value = json[key];
      return value is T ? value : fallback;
    }

    return GeneratorConfig(
      beforeText: read(JsonKeys.beforeText, fresh.beforeText),
      afterText: read(JsonKeys.afterText, fresh.afterText),
      middle:
          GeneratorMiddle.values.asNameMap()[json[JsonKeys.generatorMiddle]] ??
          fresh.middle,
      count: read(JsonKeys.generatorCount, fresh.count).clamp(1, maxCount),
      repeatEach: read(
        JsonKeys.generatorRepeatEach,
        fresh.repeatEach,
      ).clamp(1, maxRepeatEach),
      step: read(JsonKeys.generatorStep, fresh.step).clamp(1, maxStep),
      unit:
          GeneratorUnit.values.asNameMap()[json[JsonKeys.generatorUnit]] ??
          fresh.unit,
      backwards: read(JsonKeys.generatorBackwards, fresh.backwards),
      weekdays: _weekdaysFrom(json[JsonKeys.generatorWeekdays]),
      dateFormat: _dateFormatFrom(json[JsonKeys.dateFormat]),
      numberStart: read(
        JsonKeys.generatorNumberStart,
        fresh.numberStart,
      ).clamp(minNumberStart, maxNumberStart),
      separator: read(JsonKeys.generatorSeparator, fresh.separator),
      beforeSeriesText: read(
        JsonKeys.generatorBeforeSeriesText,
        fresh.beforeSeriesText,
      ),
      afterSeriesText: read(
        JsonKeys.generatorAfterSeriesText,
        fresh.afterSeriesText,
      ),
      counters: _countersFrom(json[JsonKeys.counters]),
    );
  }

  static Set<int> _weekdaysFrom(Object? value) {
    if (value is! List) return everyWeekday;
    final kept = value.whereType<int>().where(everyWeekday.contains).toSet();
    return kept.isEmpty ? everyWeekday : Set.unmodifiable(kept);
  }

  /// Only a pattern the sheet offers: `intl` writes any other string too,
  /// as whatever its letters happen to mean.
  static String? _dateFormatFrom(Object? value) =>
      value is String && MarkdownConstants.dateFormatChoices.contains(value)
      ? value
      : null;

  /// Stops at the first entry it cannot read: skipping it would move the
  /// next one up, and `{c1}` would count `{c2}`'s counter. An operation
  /// this build does not know is one of those, though [CounterOp.fromJson]
  /// reads it as an increment: an insert would count what was never asked
  /// for.
  static List<CounterBinding> _countersFrom(Object? value) {
    if (value is! List) return const [];
    final bindings = <CounterBinding>[];
    for (final entry in value.take(maxCounters)) {
      if (entry is! Map<String, dynamic>) break;
      final id = entry[JsonKeys.counterId];
      final op = entry[JsonKeys.counterOp];
      if (id is! String ||
          id.isEmpty ||
          (op != null && !CounterOp.values.asNameMap().containsKey(op))) {
        break;
      }
      bindings.add(CounterBinding.fromJson(entry));
    }
    return List.unmodifiable(bindings);
  }

  /// Serializes the config to a JSON string for database storage.
  String encode() => jsonEncode(toJson());

  /// Reads what [encode] wrote. Throws on a string that is no JSON object;
  /// the settings service answers that with [fresh].
  static GeneratorConfig decode(String jsonStr) =>
      GeneratorConfig.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);

  /// A number outside its range is clamped to it, so a field hands over what
  /// was typed, and of [counters] the first [maxCounters] are kept. The
  /// collections are copied: one changed later does not change the config.
  GeneratorConfig copyWith({
    String? beforeText,
    String? afterText,
    GeneratorMiddle? middle,
    int? count,
    int? repeatEach,
    int? step,
    GeneratorUnit? unit,
    bool? backwards,
    Set<int>? weekdays,
    String? dateFormat,
    bool clearDateFormat = false,
    int? numberStart,
    String? separator,
    String? beforeSeriesText,
    String? afterSeriesText,
    List<CounterBinding>? counters,
  }) {
    return GeneratorConfig(
      beforeText: beforeText ?? this.beforeText,
      afterText: afterText ?? this.afterText,
      middle: middle ?? this.middle,
      count: (count ?? this.count).clamp(1, maxCount),
      repeatEach: (repeatEach ?? this.repeatEach).clamp(1, maxRepeatEach),
      step: (step ?? this.step).clamp(1, maxStep),
      unit: unit ?? this.unit,
      backwards: backwards ?? this.backwards,
      weekdays: Set.unmodifiable(weekdays ?? this.weekdays),
      dateFormat: clearDateFormat ? null : (dateFormat ?? this.dateFormat),
      numberStart: (numberStart ?? this.numberStart).clamp(
        minNumberStart,
        maxNumberStart,
      ),
      separator: separator ?? this.separator,
      beforeSeriesText: beforeSeriesText ?? this.beforeSeriesText,
      afterSeriesText: afterSeriesText ?? this.afterSeriesText,
      counters: List.unmodifiable(
        (counters ?? this.counters).take(maxCounters),
      ),
    );
  }

  @override
  List<Object?> get props => [
    beforeText,
    afterText,
    middle,
    count,
    repeatEach,
    step,
    unit,
    backwards,
    weekdays,
    dateFormat,
    numberStart,
    separator,
    beforeSeriesText,
    afterSeriesText,
    counters,
  ];
}

/// One use of the Generator: the [config] and the days it runs between.
/// Only the calendar day of [start] and [until] is read, and compared.
class GeneratorRequest extends Equatable {
  final GeneratorConfig config;
  final DateTime start;

  /// The last day a date series may reach — the earliest one when it runs
  /// backwards — or null to write [GeneratorConfig.count] values.
  final DateTime? until;

  const GeneratorRequest({
    required this.config,
    required this.start,
    this.until,
  });

  GeneratorRequest copyWith({
    GeneratorConfig? config,
    DateTime? start,
    DateTime? until,
    bool clearUntil = false,
  }) {
    return GeneratorRequest(
      config: config ?? this.config,
      start: start ?? this.start,
      until: clearUntil ? null : (until ?? this.until),
    );
  }

  @override
  List<Object?> get props => [config, _dayOf(start), _dayOf(until)];

  static DateTime? _dayOf(DateTime? moment) => moment == null
      ? null
      : DateTime.utc(moment.year, moment.month, moment.day);
}
