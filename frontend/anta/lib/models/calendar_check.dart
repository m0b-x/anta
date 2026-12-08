import 'dart:convert';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../constants/event_alerts.dart';

/// How a check's rules combine. Every enum of this file is stored by name:
/// the names are frozen and values are only ever appended
/// (`docs/calendar-checks-roadmap.md` §4.1).
enum CheckMatch { all, any }

/// What a rule counts (G).
enum CheckMeasure { times, days, hours, minutes, missed, tasks, number }

enum CheckComparison { atLeast, atMost }

/// How a number is found in a text (B): by the label before it, or by a
/// custom pattern.
enum CheckNumberMode { label, pattern }

/// What a rule makes of the numbers a period's texts hold (I).
enum CheckNumberUse {
  total,
  average,
  highest,
  lowest,
  timesAtLeast,
  timesAtMost,
}

/// The days of a leap year, the longest a yearly check's period runs.
const int _leapYearDays = 366;

/// The most days [period] can hold — a 31-day month, a leap year — the
/// ceiling of a `days` target. Here, not beside the rule's other problems,
/// so the model judges a period without importing the judge of whole rules.
int checkPeriodMostDays(TargetPeriod period) => switch (period) {
  TargetPeriod.day => 1,
  TargetPeriod.week => DateTime.daysPerWeek,
  TargetPeriod.month => CheckMetrics.monthDaySlots,
  TargetPeriod.year => _leapYearDays,
};

/// Where a check's history begins (M).
enum CheckStart { firstEvent, created, date }

/// One of a check's two notifications (U): the result, or the reminder.
///
/// [offset] reads per kind: a result's is 0 (the period's last day) or 1
/// (the day after); a reminder's is the days before the period's last day.
class CheckNotice extends Equatable {
  final bool on;
  final int offset;

  /// Local minute of day, `0..lastMinute`.
  final int minute;

  static const int lastMinute = Duration.minutesPerDay - 1;

  /// The widest result offset: the day after the period.
  static const int maxResultOffset = 1;

  const CheckNotice({
    this.on = false,
    this.offset = 0,
    this.minute = kDefaultAlertDayMinute,
  }) : assert(offset >= 0),
       assert(minute >= 0 && minute <= lastMinute);

  /// The widest reminder offset over [period]: its shortest length less
  /// one, so the reminder's day is inside every period of the kind — a
  /// month's 27 (AH) — and 30 for a year. A decoded offset above it reads
  /// as it.
  static int maxReminderOffset(TargetPeriod period) => switch (period) {
    TargetPeriod.day => 0,
    TargetPeriod.week => DateTime.daysPerWeek - 1,
    TargetPeriod.month => CheckMetrics.reminderMonthMaxOffset,
    TargetPeriod.year => CheckMetrics.reminderMaxOffset,
  };

  /// What a result never set — still `const CheckNotice()` — becomes the
  /// first time it is switched on (`sheets.md` §5.1): the last day at 20:00.
  /// Shown before that under its off switch (EG), so switching it on changes
  /// nothing on screen but the switch.
  static const CheckNotice resultSeed = CheckNotice(
    on: true,
    minute: CheckMetrics.resultSeedMinute,
  );

  /// The reminder's like [resultSeed]: two days before at 18:00, the days
  /// clamped under [period]'s ceiling.
  static CheckNotice reminderSeed(TargetPeriod period) => CheckNotice(
    on: true,
    offset: math.min(
      CheckMetrics.reminderSeedOffset,
      maxReminderOffset(period),
    ),
    minute: CheckMetrics.reminderSeedMinute,
  );

  /// This reminder with its days before under [period]'s ceiling, on or
  /// off (CH): what an editor's draft carries and what its Save lands, since
  /// a higher offset is not storable.
  CheckNotice reminderWithin(TargetPeriod period) {
    final most = maxReminderOffset(period);
    return offset <= most ? this : copyWith(offset: most);
  }

  CheckNotice copyWith({bool? on, int? offset, int? minute}) {
    return CheckNotice(
      on: on ?? this.on,
      offset: offset ?? this.offset,
      minute: minute ?? this.minute,
    );
  }

  @override
  List<Object?> get props => [on, offset, minute];
}

/// How a `number` rule reads its value from a text.
class CheckNumber extends Equatable {
  final CheckNumberMode mode;

  /// The label, or the pattern, per [mode].
  final String key;

  final CheckNumberUse use;

  /// The bar of the two "times" uses; kept and unread by the others.
  final num threshold;

  const CheckNumber({
    this.mode = CheckNumberMode.label,
    this.key = '',
    this.use = CheckNumberUse.total,
    this.threshold = 0,
  });

  CheckNumber copyWith({
    CheckNumberMode? mode,
    String? key,
    CheckNumberUse? use,
    num? threshold,
  }) {
    return CheckNumber(
      mode: mode ?? this.mode,
      key: key ?? this.key,
      use: use ?? this.use,
      threshold: threshold ?? this.threshold,
    );
  }

  @override
  List<Object?> get props => [mode, key, use, threshold];
}

/// One rule of a check (F): categories, what is counted, at least / at most
/// a target, an optional text filter.
class CheckRule extends Equatable {
  /// Empty means every category of mine.
  final Set<String> categoryIds;

  final CheckMeasure measure;
  final CheckComparison comparison;
  final num target;

  /// `''` is no filter.
  final String contains;

  /// Set exactly when [measure] is [CheckMeasure.number]; a payload without
  /// it on such a rule decodes unreadable.
  final CheckNumber? number;

  const CheckRule({
    this.categoryIds = const {},
    this.measure = CheckMeasure.times,
    this.comparison = CheckComparison.atLeast,
    this.target = 1,
    this.contains = '',
    this.number,
  });

  CheckRule copyWith({
    Set<String>? categoryIds,
    CheckMeasure? measure,
    CheckComparison? comparison,
    num? target,
    String? contains,
    CheckNumber? number,
    bool clearNumber = false,
  }) {
    return CheckRule(
      categoryIds: categoryIds ?? this.categoryIds,
      measure: measure ?? this.measure,
      comparison: comparison ?? this.comparison,
      target: target ?? this.target,
      contains: contains ?? this.contains,
      number: clearNumber ? null : (number ?? this.number),
    );
  }

  @override
  List<Object?> get props => [
    categoryIds,
    measure,
    comparison,
    target,
    contains,
    number,
  ];
}

/// [CalendarCheck.judging]: equal for two checks that judge every period
/// alike.
final class CheckJudging extends Equatable {
  final CalendarCheck _check;

  const CheckJudging._(this._check);

  @override
  List<Object?> get props => [
    _check.period,
    _check.match,
    _check.rules,
    _check.start,
    _check.startDay,
    _check.excused,
    _check.createdAt,
  ];
}

/// A standing rule over calendar categories, judged per calendar period
/// (`docs/calendar-checks-roadmap.md` §4.1, **v59**).
///
/// Stored in `calendar_checks` as a digest is in `event_digests`: [id],
/// [name], [enabled], [sortOrder] and [createdAt] are the row's columns, the
/// rest is the one blob [encodePayload] writes and [CalendarCheck.fromRow]
/// reads. Words never live here: a rule's sentence and a derived name come
/// from `CheckLabels`.
class CalendarCheck extends Equatable {
  final String id;

  /// What the user called it, or `''` for a name read from the rules.
  final String name;

  final TargetPeriod period;
  final CheckMatch match;

  /// One to [CheckMetrics.maxRules]; empty only on an unreadable row.
  final List<CheckRule> rules;

  final CheckStart start;

  /// The first day judged, date-only UTC; read when [start] is
  /// [CheckStart.date].
  final DateTime? startDay;

  /// The left-out periods (N), each by a date-only UTC day.
  final Set<DateTime> excused;

  final CheckNotice result;
  final CheckNotice reminder;

  /// False is paused (AA).
  final bool enabled;

  /// Display position: appended on create.
  final int sortOrder;

  final DateTime createdAt;

  /// False when [CalendarCheck.fromRow] could not read the stored payload
  /// and fell back to placeholders. Never stored and not part of equality:
  /// it is how this build read the row. Such a check is judged, armed and
  /// written back by nothing — a re-save would replace a newer build's
  /// payload with the placeholders; only a delete may touch it.
  final bool isReadable;

  /// The payload version this build writes and the highest it reads.
  static const int payloadVersion = 1;

  const CalendarCheck({
    required this.id,
    this.name = '',
    this.period = TargetPeriod.week,
    this.match = CheckMatch.all,
    this.rules = const [],
    this.start = CheckStart.firstEvent,
    this.startDay,
    this.excused = const {},
    this.result = const CheckNotice(),
    this.reminder = const CheckNotice(),
    this.enabled = true,
    this.sortOrder = 0,
    required this.createdAt,
    this.isReadable = true,
  });

  /// Whether either notice is on — the row's `notifies` column, whatever
  /// [enabled] says.
  bool get notifies => result.on || reminder.on;

  /// What decides this check's verdicts and nothing else: the report
  /// service keeps a judged year under it and the Checks page's bloc a row's
  /// streak, so a rename, a pause, a re-sort or a notice change keeps both,
  /// while a changed rule, start or left-out day starts again.
  CheckJudging get judging => CheckJudging._(this);

  /// What an editor's Save writes when this is its draft, [from] the draft
  /// it opened with and [stored] the check as the store holds it at the
  /// Save (EH). Each unit the form edits — the name, the period, the match,
  /// the rules, the start with its day, the result, the reminder — is this
  /// draft's only where it differs from [from]; every other unit, and every
  /// field the form never shows, is [stored]'s. An editor that stood open
  /// over a pull, or under a second editor, so never writes back its copy
  /// of what was changed meanwhile; where both sides changed one unit, the
  /// editor's wins: the user saw it and chose it.
  ///
  /// The draft's reminder is compared with the opened one as this draft's
  /// period would clamp it: a changed period alone moves the draft's clamped
  /// offset with the reminder untouched. The draft's is never clamped under
  /// the opened period too: a reminder raised past that ceiling, in the edit
  /// that widened the period, would read as untouched and the store's days
  /// be written in its place. The one taken lands under the period that
  /// results.
  ///
  /// Every and the rules land as one pair when the pair the fields make
  /// holds a rule its period cannot take — the days-too-many judgement the
  /// form's Save holds on — and this draft's own pair can (EL): a
  /// monthly "at least 10 days" made weekly elsewhere and raised to 20 here
  /// lands as the form's month and 20, never as a week asking for 20 days.
  ///
  /// Every field is named here, edited or kept, through the constructor and
  /// never a `copyWith`: a field the model gains must be put on one side,
  /// or the count in `calendar_check_test.dart` fails.
  CalendarCheck landOn(CalendarCheck stored, {required CalendarCheck from}) {
    final keepsStart = start == from.start && startDay == from.startDay;
    var landedPeriod = period == from.period ? stored.period : period;
    var landedRules = listEquals(rules, from.rules) ? stored.rules : rules;
    if (!_periodTakes(landedRules, landedPeriod) &&
        _periodTakes(rules, period)) {
      landedPeriod = period;
      landedRules = rules;
    }
    final keepsReminder = reminder == from.reminder.reminderWithin(period);
    return CalendarCheck(
      // Edited: this draft's where its user changed it.
      name: name == from.name ? stored.name : name,
      period: landedPeriod,
      match: match == from.match ? stored.match : match,
      rules: landedRules,
      start: keepsStart ? stored.start : start,
      startDay: keepsStart ? stored.startDay : startDay,
      result: result == from.result ? stored.result : result,
      reminder: (keepsReminder ? stored.reminder : reminder).reminderWithin(
        landedPeriod,
      ),
      // Kept: what the form never shows.
      id: stored.id,
      excused: stored.excused,
      enabled: stored.enabled,
      sortOrder: stored.sortOrder,
      createdAt: stored.createdAt,
      isReadable: stored.isReadable,
    );
  }

  /// Whether [period] can hold every target of [rules]. Only the period's
  /// own problem counts: a category gone or a pattern spent is no fault of
  /// the pair, and the form says those once it opens. A days rule alone is
  /// judged, so no number reader is built inside the store's transaction.
  static bool _periodTakes(List<CheckRule> rules, TargetPeriod period) =>
      rules.every(
        (rule) =>
            rule.measure != CheckMeasure.days ||
            rule.target <= checkPeriodMostDays(period),
      );

  /// The left-out days once the period from [start] to [end] is left out
  /// ([leaveOut]) or counted again (N, EI): left out, its start joins the
  /// set; counted again, every stored day the period holds leaves it, since
  /// a stored day need not be its start once the week start has moved.
  Set<DateTime> excusedWith({
    required DateTime start,
    required DateTime end,
    required bool leaveOut,
  }) => leaveOut
      ? {...excused, start}
      : {
          for (final day in excused)
            if (day.isBefore(start) || day.isAfter(end)) day,
        };

  CalendarCheck copyWith({
    String? id,
    String? name,
    TargetPeriod? period,
    CheckMatch? match,
    List<CheckRule>? rules,
    CheckStart? start,
    DateTime? startDay,
    bool clearStartDay = false,
    Set<DateTime>? excused,
    CheckNotice? result,
    CheckNotice? reminder,
    bool? enabled,
    int? sortOrder,
    DateTime? createdAt,
  }) {
    return CalendarCheck(
      id: id ?? this.id,
      name: name ?? this.name,
      period: period ?? this.period,
      match: match ?? this.match,
      rules: rules ?? this.rules,
      start: start ?? this.start,
      startDay: clearStartDay ? null : (startDay ?? this.startDay),
      excused: excused ?? this.excused,
      result: result ?? this.result,
      reminder: reminder ?? this.reminder,
      enabled: enabled ?? this.enabled,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      isReadable: isReadable,
    );
  }

  static const String _v = 'v';
  static const String _period = 'period';
  static const String _match = 'match';
  static const String _start = 'start';
  static const String _startDay = 'startDay';
  static const String _rules = 'rules';
  static const String _cats = 'cats';
  static const String _measure = 'measure';
  static const String _cmp = 'cmp';
  static const String _target = 'target';
  static const String _contains = 'contains';
  static const String _num = 'num';
  static const String _mode = 'mode';
  static const String _key = 'key';
  static const String _use = 'use';
  static const String _threshold = 'threshold';
  static const String _excused = 'excused';
  static const String _result = 'result';
  static const String _reminder = 'reminder';
  static const String _on = 'on';
  static const String _offset = 'offset';
  static const String _minute = 'minute';

  /// The stored blob (§4.2): everything but the row's own columns. Sets are
  /// written sorted so one check always writes one blob, and a whole-number
  /// target as an int so `5` never reads back as `5.0` on another platform.
  String encodePayload() => jsonEncode({
    _v: payloadVersion,
    _period: period.name,
    _match: match.name,
    _start: start.name,
    _startDay: startDay == null ? null : dayKey(startDay!),
    _rules: [for (final rule in rules) _encodeRule(rule)],
    _excused: [for (final day in excused) dayKey(day)]..sort(),
    _result: _encodeNotice(result),
    _reminder: _encodeNotice(reminder),
  });

  static Map<String, Object?> _encodeRule(CheckRule rule) => {
    _cats: rule.categoryIds.toList()..sort(),
    _measure: rule.measure.name,
    _cmp: rule.comparison.name,
    _target: _wholeAsInt(rule.target),
    _contains: rule.contains,
    if (rule.number case final number?)
      _num: {
        _mode: number.mode.name,
        _key: number.key,
        _use: number.use.name,
        _threshold: _wholeAsInt(number.threshold),
      },
  };

  static Map<String, Object?> _encodeNotice(CheckNotice notice) => {
    _on: notice.on,
    _offset: notice.offset,
    _minute: notice.minute,
  };

  static num _wholeAsInt(num value) =>
      value is double && value.isFinite && value == value.truncateToDouble()
      ? value.toInt()
      : value;

  /// Reads [encodePayload]'s output and **never throws**, so one bad blob
  /// cannot hide the other checks.
  ///
  /// One rule for every field this build writes, so a damaged or foreign
  /// value can never widen a check (an entry dropped from `cats` would
  /// leave "every category"):
  ///
  /// - **absent** (or JSON `null`) → its default: `startDay` none,
  ///   `contains` no filter, `num` none, `threshold` 0, `excused` none, a
  ///   notice off, its `on` false, `offset` 0, `minute`
  ///   [kDefaultAlertDayMinute]. The fields without a default — `v`,
  ///   `period`, `match`, `start`, `rules`, and per rule `cats`, `measure`,
  ///   `cmp`, `target`, and per `num` `mode`, `key`, `use` — are required,
  ///   and a missing one is the next case.
  /// - **present with the wrong type, an entry of the wrong type, or an
  ///   unknown enum name** → the check is unreadable: a placeholder with
  ///   [isReadable] and [enabled] false, never judged, never written back,
  ///   deletable. So are a `v` outside `1..payloadVersion`, no rule or more
  ///   than [CheckMetrics.maxRules], a `cats` entry that is not a non-empty
  ///   string, an `excused` entry that is not a `yyyy-MM-dd` day, a
  ///   `number` rule without its `num`, and a date start without its day.
  /// - **a number outside its range** → clamped, since limits may differ
  ///   between builds: targets and thresholds to `0..targetMax`, the minute
  ///   to the day, the offsets to their kind's range; left-out days past
  ///   [CheckMetrics.maxExcused] keep the newest.
  /// - **present and well-formed** → read. An unknown key is ignored.
  factory CalendarCheck.fromRow({
    required String id,
    required String name,
    required String payload,
    bool enabled = true,
    int sortOrder = 0,
    required DateTime createdAt,
  }) {
    try {
      final json = jsonDecode(payload);
      if (json is! Map) throw const _Unreadable('not an object');
      final v = json[_v];
      if (v is! int || v < 1 || v > payloadVersion) {
        throw _Unreadable('version $v');
      }
      final period = _enum(TargetPeriod.values, json[_period]);
      final start = _enum(CheckStart.values, json[_start]);
      final rawStartDay = json[_startDay];
      final startDay = rawStartDay == null ? null : _day(rawStartDay);
      if (start == CheckStart.date && startDay == null) {
        throw const _Unreadable('a date start without its day');
      }
      final rawRules = json[_rules];
      if (rawRules is! List ||
          rawRules.isEmpty ||
          rawRules.length > CheckMetrics.maxRules) {
        throw const _Unreadable('rules');
      }
      return CalendarCheck(
        id: id,
        name: name,
        period: period,
        match: _enum(CheckMatch.values, json[_match]),
        rules: List.unmodifiable(rawRules.map(_decodeRule)),
        start: start,
        startDay: startDay,
        excused: _decodeExcused(json[_excused]),
        result: _decodeNotice(json[_result], CheckNotice.maxResultOffset),
        reminder: _decodeNotice(
          json[_reminder],
          CheckNotice.maxReminderOffset(period),
        ),
        enabled: enabled,
        sortOrder: sortOrder,
        createdAt: createdAt,
      );
    } catch (e) {
      debugPrint('[CalendarCheck] Unreadable payload of $id: $e');
      return CalendarCheck(
        id: id,
        name: name,
        enabled: false,
        sortOrder: sortOrder,
        createdAt: createdAt,
        isReadable: false,
      );
    }
  }

  static CheckRule _decodeRule(Object? raw) {
    if (raw is! Map) throw const _Unreadable('a rule');
    final cats = raw[_cats];
    if (cats is! List) throw const _Unreadable('categories');
    final measure = _enum(CheckMeasure.values, raw[_measure]);
    final rawNumber = raw[_num];
    final number = rawNumber == null ? null : _decodeNumber(rawNumber);
    if (measure == CheckMeasure.number && number == null) {
      throw const _Unreadable('a number rule without its num');
    }
    return CheckRule(
      categoryIds: Set.unmodifiable({
        for (final id in cats)
          id is String && id.isNotEmpty
              ? id
              : throw _Unreadable('category $id'),
      }),
      measure: measure,
      comparison: _enum(CheckComparison.values, raw[_cmp]),
      target: _clampTarget(raw[_target]),
      contains: _optional<String>(raw[_contains], '', 'contains'),
      number: number,
    );
  }

  static CheckNumber _decodeNumber(Object? raw) {
    if (raw is! Map) throw const _Unreadable('num');
    final key = raw[_key];
    if (key is! String) throw const _Unreadable('num key');
    final threshold = raw[_threshold];
    return CheckNumber(
      mode: _enum(CheckNumberMode.values, raw[_mode]),
      key: key,
      use: _enum(CheckNumberUse.values, raw[_use]),
      threshold: threshold == null ? 0 : _clampTarget(threshold),
    );
  }

  static num _clampTarget(Object? raw) {
    if (raw is! num || raw.isNaN) throw const _Unreadable('a target');
    return raw.clamp(0, CheckMetrics.targetMax);
  }

  /// An absent notice is an off one: it arms nothing.
  static CheckNotice _decodeNotice(Object? raw, int maxOffset) {
    if (raw == null) return const CheckNotice();
    if (raw is! Map) throw const _Unreadable('a notice');
    return CheckNotice(
      on: _optional<bool>(raw[_on], false, 'notice on'),
      offset: _optional<int>(
        raw[_offset],
        0,
        'notice offset',
      ).clamp(0, maxOffset),
      minute: _optional<int>(
        raw[_minute],
        kDefaultAlertDayMinute,
        'notice minute',
      ).clamp(0, CheckNotice.lastMinute),
    );
  }

  static Set<DateTime> _decodeExcused(Object? raw) {
    if (raw == null) return const {};
    if (raw is! List) throw const _Unreadable('excused');
    final days = <DateTime>{for (final entry in raw) _day(entry)};
    if (days.length <= CheckMetrics.maxExcused) return Set.unmodifiable(days);
    final newest = days.toList()..sort((a, b) => b.compareTo(a));
    return Set.unmodifiable(newest.take(CheckMetrics.maxExcused));
  }

  static T _enum<T extends Enum>(List<T> values, Object? raw) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
    throw _Unreadable('enum $raw');
  }

  /// [raw] when it has type [T], [fallback] when it is absent.
  static T _optional<T>(Object? raw, T fallback, String what) {
    return switch (raw) {
      null => fallback,
      final T value => value,
      _ => throw _Unreadable(what),
    };
  }

  static DateTime _day(Object? raw) =>
      parseDay(raw) ?? (throw _Unreadable('day $raw'));

  /// A date-only UTC day as the payload writes it, `yyyy-MM-dd`.
  static String dayKey(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  static final RegExp _dayPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// [dayKey]'s inverse as `DateTime.utc(y, m, d)`, or null for anything
  /// that is not a real calendar day in that form.
  static DateTime? parseDay(Object? raw) {
    if (raw is! String) return null;
    final match = _dayPattern.firstMatch(raw);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime.utc(year, month, day);
    if (date.month != month || date.day != day) return null;
    return date;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    period,
    match,
    rules,
    start,
    startDay,
    excused,
    result,
    reminder,
    enabled,
    sortOrder,
    createdAt,
  ];
}

/// Why [CalendarCheck.fromRow] gave up; caught there, never thrown out.
class _Unreadable implements Exception {
  final String what;

  const _Unreadable(this.what);

  @override
  String toString() => 'unreadable: $what';
}
