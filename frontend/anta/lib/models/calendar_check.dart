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

/// The days of a common year, the shortest a yearly check's period runs.
const int _commonYearDays = 365;

/// February's days in a common year, the shortest month.
const int _shortestMonthDays = 28;

/// The most days [shape] can hold — a 31-day month, a leap year, N of them
/// — the ceiling of a `days` target. Here, not beside the rule's other
/// problems, so the model judges a period without importing the judge of
/// whole rules.
int checkPeriodMostDays(PeriodShape shape) => shape.mostDays;

/// A custom period's kind (§11.3.1): [every] [unit]s above one, or a
/// one-time timeframe of [onceDays] days, which carries its check's unit
/// and count as stored but is bounded by its days alone. Never a calendar
/// shape: a check that is one hands out its [TargetPeriod] itself (EZ), so
/// a shape compared with a unit is never equal to it by accident.
final class CheckShape extends Equatable implements PeriodShape {
  @override
  final TargetPeriod unit;

  @override
  final int every;

  @override
  final int? onceDays;

  const CheckShape({required this.unit, this.every = 1, this.onceDays})
    : assert(every >= 1),
      assert(onceDays == null || onceDays >= 1),
      assert(every != 1 || onceDays != null, 'a calendar shape');

  @override
  List<Object?> get props => [unit, every, onceDays];
}

/// The bounds and the words' key of any period's kind, read alike from a
/// [TargetPeriod] and a [CheckShape].
extension PeriodShapeBounds on PeriodShape {
  /// One calendar unit, repeating: exactly a shipped period.
  bool get isCalendar => every == 1 && onceDays == null;

  /// One timeframe judged once.
  bool get isOnce => onceDays != null;

  /// The fewest days a period of this kind holds: exact for days, weeks and
  /// a one-time timeframe, a safe lower bound for months and years.
  int get leastDays =>
      onceDays ??
      every *
          switch (unit) {
            TargetPeriod.day => 1,
            TargetPeriod.week => DateTime.daysPerWeek,
            TargetPeriod.month => _shortestMonthDays,
            TargetPeriod.year => _commonYearDays,
          };

  /// The most days a period of this kind holds: exact for days, weeks and a
  /// one-time timeframe, a safe upper bound for months and years.
  int get mostDays =>
      onceDays ??
      every *
          switch (unit) {
            TargetPeriod.day => 1,
            TargetPeriod.week => DateTime.daysPerWeek,
            TargetPeriod.month => CheckMetrics.monthDaySlots,
            TargetPeriod.year => _leapYearDays,
          };

  /// What an ARB select over a period takes: the unit's name for a calendar
  /// shape, `other` for every other, which those selects already carry.
  String get selectName => isCalendar ? unit.name : 'other';
}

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

  /// The widest reminder offset over [shape]: its shortest length less
  /// one, so the reminder's day is inside every period of the kind — a
  /// month's 27 (AH) — and never above 30, a year's (FF). A decoded offset
  /// above it reads as it.
  static int maxReminderOffset(PeriodShape shape) =>
      math.min(shape.leastDays - 1, CheckMetrics.reminderMaxOffset);

  /// What a result never set — still `const CheckNotice()` — becomes the
  /// first time it is switched on (`sheets.md` §5.1): the last day at 20:00.
  /// Shown before that under its off switch (EG), so switching it on changes
  /// nothing on screen but the switch.
  static const CheckNotice resultSeed = CheckNotice(
    on: true,
    minute: CheckMetrics.resultSeedMinute,
  );

  /// The reminder's like [resultSeed]: two days before at 18:00, the days
  /// clamped under [shape]'s ceiling.
  static CheckNotice reminderSeed(PeriodShape shape) => CheckNotice(
    on: true,
    offset: math.min(CheckMetrics.reminderSeedOffset, maxReminderOffset(shape)),
    minute: CheckMetrics.reminderSeedMinute,
  );

  /// This reminder with its days before under [shape]'s ceiling, on or
  /// off (CH): what an editor's draft carries and what its Save lands, since
  /// a higher offset is not storable.
  CheckNotice reminderWithin(PeriodShape shape) {
    final most = maxReminderOffset(shape);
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
    _check.every,
    _check.once,
    _check.match,
    _check.rules,
    _check.start,
    _check.startDay,
    _check.endDay,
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

  /// The unit a period is counted in; with [every] 1 and not [once], the
  /// whole period. [shape] is the kind every judgement reads.
  final TargetPeriod period;

  /// How many [period]s one period holds (ET): 1 is the calendar unit, up
  /// to [CheckMetrics.everyMaxOf] it.
  final int every;

  /// One timeframe from [startDay] through [endDay], judged once as a whole
  /// (EV); both days and a date start are then required.
  final bool once;

  final CheckMatch match;

  /// One to [CheckMetrics.maxRules]; empty only on an unreadable row.
  final List<CheckRule> rules;

  final CheckStart start;

  /// The first day judged, date-only UTC; read when [start] is
  /// [CheckStart.date]. With a custom length it is also the day the periods
  /// are counted from, whatever [start] is (EU): a first-event check stores
  /// the day its length was chosen.
  final DateTime? startDay;

  /// The last day, date-only UTC, or null for none (EW): a repeating
  /// check's last period is the one that holds it, a one-time check's
  /// timeframe ends on it.
  final DateTime? endDay;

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

  /// The payload version this build writes for a check that uses [every],
  /// [once] or [endDay], and the highest it reads; every other check is
  /// still written as version 1 (EY).
  static const int payloadVersion = 2;

  /// The version a check that uses nothing of version 2 is written as, so
  /// an older build keeps reading and editing it.
  static const int _plainVersion = 1;

  const CalendarCheck({
    required this.id,
    this.name = '',
    this.period = TargetPeriod.week,
    this.every = 1,
    this.once = false,
    this.match = CheckMatch.all,
    this.rules = const [],
    this.start = CheckStart.firstEvent,
    this.startDay,
    this.endDay,
    this.excused = const {},
    this.result = const CheckNotice(),
    this.reminder = const CheckNotice(),
    this.enabled = true,
    this.sortOrder = 0,
    required this.createdAt,
    this.isReadable = true,
  }) : assert(every >= 1);

  /// Whether either notice is on — the row's `notifies` column, whatever
  /// [enabled] says.
  bool get notifies => result.on || reminder.on;

  /// The kind this check is judged over: [period] itself for a calendar
  /// check, so it compares, switches and is worded exactly as before (EZ),
  /// else a [CheckShape].
  PeriodShape get shape => _shapeOf(
    period: period,
    every: every,
    once: once,
    startDay: startDay,
    endDay: endDay,
    createdAt: createdAt,
  );

  static PeriodShape _shapeOf({
    required TargetPeriod period,
    required int every,
    required bool once,
    required DateTime? startDay,
    required DateTime? endDay,
    required DateTime createdAt,
  }) {
    if (!once) {
      return every == 1 ? period : CheckShape(unit: period, every: every);
    }
    return CheckShape(
      unit: period,
      every: every,
      onceDays: _onceDays(startDay, endDay, createdAt),
    );
  }

  /// A one-time timeframe's days, both ends included. Only an in-memory
  /// draft lacks a day or ends before its first — the codec refuses such a
  /// payload — so a missing first day reads as the local day [createdAt]
  /// fell on, as the periods read it, and a missing or earlier last day as
  /// one day, never a throw.
  static int _onceDays(DateTime? startDay, DateTime? endDay, DateTime made) {
    final first = startDay ?? _madeDay(made);
    final last = endDay ?? first;
    return math.max(1, last.difference(first).inDays + 1);
  }

  /// The day a check was made, as the periods and the form read it: the
  /// local day [createdAt] fell on.
  static DateTime _madeDay(DateTime createdAt) {
    final local = createdAt.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// What decides this check's verdicts and nothing else: the report
  /// service keeps a judged year under it and the Checks page's bloc a row's
  /// streak, so a rename, a pause, a re-sort or a notice change keeps both,
  /// while a changed rule, period, start, last day or left-out day starts
  /// again.
  CheckJudging get judging => CheckJudging._(this);

  /// What an editor's Save writes when this is its draft, [from] the draft
  /// it opened with and [stored] the check as the store holds it at the
  /// Save (EH). Each unit the form edits — the name, Repeats ([period],
  /// [every] and [once]), the match, the rules, Counts from ([start], and
  /// [startDay] under a date start), Until ([endDay]), the result, the
  /// reminder — is this draft's only where it differs from [from]; every
  /// other unit, and every field the form never shows, is [stored]'s. An
  /// editor that stood open over a pull, or under a second editor, so never
  /// writes back its copy of what was changed meanwhile; where both sides
  /// changed one unit, the editor's wins: the user saw it and chose it.
  ///
  /// [startDay] means two things (FL): a date start's day, which lands with
  /// Counts from, and under any other start the day a custom length counts
  /// from (EU), which the form sets whenever the length changes and which
  /// so lands with Repeats — none under a calendar repeat, which counts from
  /// nothing. Counted with Counts from, a length changed here over a date
  /// start set elsewhere would land the form's first event and lose that
  /// date; counted with nothing, a start set to the first event here over
  /// a length made elsewhere would land a custom length with no day, which
  /// then counts from `createdAt`'s local day and moves with the reader's
  /// time zone. Where both units are the store's, so is the day as stored.
  ///
  /// The form's own conversion is not a choice (FU): a start "when it was
  /// made" that a custom length turned into a date on the day the check was
  /// made counts as Counts from untouched, so a length changed here never
  /// overwrites a start chosen on another phone. And a custom length never
  /// lands on a start "when it was made", whichever side each came from:
  /// it lands as the form would have saved it, a date start on that day,
  /// since the form opens such a check on that date and the engine would
  /// otherwise count from another day than the one the form shows. A
  /// one-time landing is left to the fallback below.
  ///
  /// The draft's reminder is compared with the opened one as this draft's
  /// shape would clamp it: a changed period alone moves the draft's clamped
  /// offset with the reminder untouched. The draft's is never clamped under
  /// the opened shape too: a reminder raised past that ceiling, in the edit
  /// that widened the period, would read as untouched and the store's days
  /// be written in its place. The one taken lands under the shape that
  /// results.
  ///
  /// What lands is never a check no form would save (EL, widened by FG): a
  /// one-time check without both days, with a start other than a date or
  /// longer than [CheckMetrics.onceMaxDays] days (FJ), a last day before a
  /// date start, or a days rule above what its shape holds. When the units
  /// as landed make one and this draft is none of them, Repeats, Counts
  /// from, Until and the rules all come from this draft: a monthly "at
  /// least 10 days" made weekly elsewhere and raised to 20 here lands as
  /// the form's month and 20, never as a week asking for 20 days; a check
  /// made one-time here, over a store that lost its last day elsewhere,
  /// lands as the form's whole timeframe.
  ///
  /// Every field is named here, edited or kept, through the constructor and
  /// never a `copyWith`: a field the model gains must be put on one side,
  /// or the count in `calendar_check_test.dart` fails.
  CalendarCheck landOn(CalendarCheck stored, {required CalendarCheck from}) {
    final keepsRepeats =
        period == from.period && every == from.every && once == from.once;
    final madeOn = _madeDay(stored.createdAt);
    final keepsStart =
        (start == from.start &&
            (start != CheckStart.date || startDay == from.startDay)) ||
        (!keepsRepeats &&
            every > 1 &&
            !once &&
            from.start == CheckStart.created &&
            start == CheckStart.date &&
            startDay == madeOn);
    final keepsUntil = endDay == from.endDay;
    var landedPeriod = keepsRepeats ? stored.period : period;
    var landedEvery = keepsRepeats ? stored.every : every;
    var landedOnce = keepsRepeats ? stored.once : once;
    var landedStart = keepsStart ? stored.start : start;
    var landedStartDay = switch (landedStart) {
      CheckStart.date => keepsStart ? stored.startDay : startDay,
      _ when keepsRepeats && keepsStart => stored.startDay,
      _ when landedEvery == 1 && !landedOnce => null,
      _ => keepsRepeats ? stored.startDay : startDay,
    };
    if (landedStart == CheckStart.created && landedEvery > 1 && !landedOnce) {
      landedStart = CheckStart.date;
      landedStartDay = madeOn;
    }
    var landedEndDay = keepsUntil ? stored.endDay : endDay;
    var landedRules = listEquals(rules, from.rules) ? stored.rules : rules;
    if (!_formWouldSave(
          period: landedPeriod,
          every: landedEvery,
          once: landedOnce,
          start: landedStart,
          startDay: landedStartDay,
          endDay: landedEndDay,
          rules: landedRules,
          createdAt: stored.createdAt,
        ) &&
        _formWouldSave(
          period: period,
          every: every,
          once: once,
          start: start,
          startDay: startDay,
          endDay: endDay,
          rules: rules,
          createdAt: createdAt,
        )) {
      landedPeriod = period;
      landedEvery = every;
      landedOnce = once;
      landedStart = start;
      landedStartDay = startDay;
      landedEndDay = endDay;
      landedRules = rules;
    }
    final keepsReminder = reminder == from.reminder.reminderWithin(shape);
    final landedShape = _shapeOf(
      period: landedPeriod,
      every: landedEvery,
      once: landedOnce,
      startDay: landedStartDay,
      endDay: landedEndDay,
      createdAt: stored.createdAt,
    );
    return CalendarCheck(
      // Edited: this draft's where its user changed it.
      name: name == from.name ? stored.name : name,
      period: landedPeriod,
      every: landedEvery,
      once: landedOnce,
      match: match == from.match ? stored.match : match,
      rules: landedRules,
      start: landedStart,
      startDay: landedStartDay,
      endDay: landedEndDay,
      result: result == from.result ? stored.result : result,
      reminder: (keepsReminder ? stored.reminder : reminder).reminderWithin(
        landedShape,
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

  /// Whether these fields make a check some form would save (FG): a
  /// one-time check has both days, a date start and at most
  /// [CheckMetrics.onceMaxDays] days — the codec's bound — a last day is never
  /// before a date start, and the shape holds every target of [rules].
  /// Only the fields' own problems count: a category gone or a pattern
  /// spent is no fault of theirs, and the form says those once it opens. A
  /// days rule alone is judged, so no number reader is built inside the
  /// store's transaction.
  static bool _formWouldSave({
    required TargetPeriod period,
    required int every,
    required bool once,
    required CheckStart start,
    required DateTime? startDay,
    required DateTime? endDay,
    required List<CheckRule> rules,
    required DateTime createdAt,
  }) {
    if (once &&
        (startDay == null ||
            endDay == null ||
            start != CheckStart.date ||
            _onceDays(startDay, endDay, createdAt) >
                CheckMetrics.onceMaxDays)) {
      return false;
    }
    if (start == CheckStart.date &&
        startDay != null &&
        endDay != null &&
        endDay.isBefore(startDay)) {
      return false;
    }
    final most = checkPeriodMostDays(
      _shapeOf(
        period: period,
        every: every,
        once: once,
        startDay: startDay,
        endDay: endDay,
        createdAt: createdAt,
      ),
    );
    return rules.every(
      (rule) => rule.measure != CheckMeasure.days || rule.target <= most,
    );
  }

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
    int? every,
    bool? once,
    CheckMatch? match,
    List<CheckRule>? rules,
    CheckStart? start,
    DateTime? startDay,
    bool clearStartDay = false,
    DateTime? endDay,
    bool clearEndDay = false,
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
      every: every ?? this.every,
      once: once ?? this.once,
      match: match ?? this.match,
      rules: rules ?? this.rules,
      start: start ?? this.start,
      startDay: clearStartDay ? null : (startDay ?? this.startDay),
      endDay: clearEndDay ? null : (endDay ?? this.endDay),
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
  static const String _every = 'every';
  static const String _once = 'once';
  static const String _endDay = 'endDay';

  /// The stored blob (§4.2): everything but the row's own columns. Sets are
  /// written sorted so one check always writes one blob, and a whole-number
  /// target as an int so `5` never reads back as `5.0` on another platform.
  ///
  /// [every], [once] and [endDay] follow the reminder, each only when it
  /// says something, and only then is the blob version 2 (EY): a check
  /// that uses none of them writes version 1's bytes, so an older build
  /// still edits it and an unchanged check re-encodes to what is stored.
  String encodePayload() {
    final usesCustom = every > 1 || once || endDay != null;
    return jsonEncode({
      _v: usesCustom ? payloadVersion : _plainVersion,
      _period: period.name,
      _match: match.name,
      _start: start.name,
      _startDay: startDay == null ? null : dayKey(startDay!),
      _rules: [for (final rule in rules) _encodeRule(rule)],
      _excused: [for (final day in excused) dayKey(day)]..sort(),
      _result: _encodeNotice(result),
      _reminder: _encodeNotice(reminder),
      if (every > 1) _every: every,
      if (once) _once: true,
      if (endDay case final day?) _endDay: dayKey(day),
    });
  }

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
  ///   [kDefaultAlertDayMinute], `every` 1, `once` false, `endDay` none.
  ///   The fields without a default — `v`, `period`, `match`, `start`,
  ///   `rules`, and per rule `cats`, `measure`, `cmp`, `target`, and per
  ///   `num` `mode`, `key`, `use` — are required, and a missing one is the
  ///   next case.
  /// - **present with the wrong type, an entry of the wrong type, or an
  ///   unknown enum name** → the check is unreadable: a placeholder with
  ///   [isReadable] and [enabled] false, never judged, never written back,
  ///   deletable. So are a `v` outside `1..payloadVersion`, no rule or more
  ///   than [CheckMetrics.maxRules], a `cats` entry that is not a non-empty
  ///   string, an `excused` or `endDay` that is not a `yyyy-MM-dd` day, a
  ///   `number` rule without its `num`, a date start without its day, and a
  ///   one-time check without `startDay` or `endDay`, with a start other
  ///   than a date, with its last day before its first, or longer than
  ///   [CheckMetrics.onceMaxDays] days — every read samples the whole
  ///   timeframe, so an unbounded one would cost thousands of years' events.
  /// - **a number outside its range** → clamped, since limits may differ
  ///   between builds: targets and thresholds to `0..targetMax`, the minute
  ///   to the day, the offsets to their kind's range under the decoded
  ///   shape, `every` to `1..` [CheckMetrics.everyMaxOf] its unit; left-out
  ///   days past [CheckMetrics.maxExcused] keep the newest.
  /// - **present and well-formed** → read. An unknown key is ignored, and a
  ///   version-1 payload reads `every`, `once` and `endDay` as unknown keys.
  ///   A repeating check whose last day is before its start, and a custom
  ///   length without `startDay`, are read (FH): the engine judges no
  ///   period of the first and counts the second from the day it was made.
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
      var every = 1;
      var once = false;
      DateTime? endDay;
      if (v > _plainVersion) {
        every = _optional<int>(
          json[_every],
          1,
          'every',
        ).clamp(1, CheckMetrics.everyMaxOf(period));
        once = _optional<bool>(json[_once], false, 'once');
        final rawEndDay = json[_endDay];
        endDay = rawEndDay == null ? null : _day(rawEndDay);
        if (once &&
            (start != CheckStart.date ||
                startDay == null ||
                endDay == null ||
                endDay.isBefore(startDay))) {
          throw const _Unreadable('a one-time timeframe without both days');
        }
        if (once &&
            _onceDays(startDay, endDay, createdAt) > CheckMetrics.onceMaxDays) {
          throw const _Unreadable('a one-time timeframe too long');
        }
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
        every: every,
        once: once,
        match: _enum(CheckMatch.values, json[_match]),
        rules: List.unmodifiable(rawRules.map(_decodeRule)),
        start: start,
        startDay: startDay,
        endDay: endDay,
        excused: _decodeExcused(json[_excused]),
        result: _decodeNotice(json[_result], CheckNotice.maxResultOffset),
        reminder: _decodeNotice(
          json[_reminder],
          CheckNotice.maxReminderOffset(
            _shapeOf(
              period: period,
              every: every,
              once: once,
              startDay: startDay,
              endDay: endDay,
              createdAt: createdAt,
            ),
          ),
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
    every,
    once,
    match,
    rules,
    start,
    startDay,
    endDay,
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
