import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../constants/analytics_metrics.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/occurrence_descriptions.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../models/calendar_event.dart';
import '../models/calendar_report.dart';
import '../models/category_profile.dart';
import '../models/date_range.dart';
import '../services/folder_search_service.dart';
import 'calendar_check_numbers.dart';
import 'calendar_check_periods.dart';
import 'calendar_report_builder.dart';
import 'category_allowlist.dart';
import 'lru_cache.dart';
import 'task_count.dart';

/// The Report's sampling of one span, indexed by day for the checks
/// (`CalendarReportService.sampling`'s output): the events in scope by id,
/// their resolved categories, the per-day texts, the effective profiles and
/// the samples, a partner's never among them.
final class CheckSampleSet {
  final Map<String, CalendarEvent> events;
  final Map<String, String> categoryOf;
  final Map<String, Map<DateTime, String>> overrides;
  final Map<String, EffectiveProfile> profiles;
  final Map<DateTime, List<ReportSample>> _byDay;

  /// Folded titles, per event, the first time a filter reads one.
  final Map<String, String> _foldedTitles = {};

  CheckSampleSet({
    required this.events,
    required this.categoryOf,
    required this.overrides,
    required this.profiles,
    required Iterable<ReportSample> samples,
  }) : _byDay = _index(samples);

  static Map<DateTime, List<ReportSample>> _index(
    Iterable<ReportSample> samples,
  ) {
    final byDay = <DateTime, List<ReportSample>>{};
    for (final sample in samples) {
      (byDay[sample.day] ??= []).add(sample);
    }
    return byDay;
  }

  /// The samples of [day], in the sampler's order.
  List<ReportSample> on(DateTime day) => _byDay[day] ?? const [];

  /// What [event] shows on [day] — the builder's `_textFor`: a present
  /// per-day text wins, `''` included.
  String? textFor(CalendarEvent event, DateTime day) =>
      overrides[event.id]?[day] ?? event.description;

  String foldedTitleOf(CalendarEvent event) =>
      _foldedTitles[event.id] ??= normalizeForSearch(event.title);
}

/// One occurrence a rule takes, sorted by how it counts (§4.4).
enum _Kind { happened, missed, planned }

typedef _Taken = ({ReportSample sample, CalendarEvent event, _Kind kind});

/// Judges checks over periods (`docs/calendar-checks-roadmap.md` §4.4–§4.6).
/// Pure: the sampling, today and the category reader come in, verdicts go
/// out; no clock, no facade.
abstract final class CalendarCheckEvaluator {
  /// Why [check] is not judged, or null: unreadable (§4.2); a rule whose
  /// category ids name none [isMyCategory] knows (Z); a stored pattern, or
  /// an empty label, its reader refuses (AI); a pattern spent for the
  /// session (AW). A refused pattern wins over a spent one: it is the one
  /// the owner must fix first.
  static CheckBlock? blockOf(
    CalendarCheck check, {
    required bool Function(String categoryId) isMyCategory,
  }) {
    if (!check.isReadable || check.rules.isEmpty) return CheckBlock.unreadable;
    for (final rule in check.rules) {
      if (rule.categoryIds.isNotEmpty && !rule.categoryIds.any(isMyCategory)) {
        return CheckBlock.needsCategory;
      }
    }
    CheckBlock? block;
    for (final rule in check.rules) {
      final number = rule.number;
      if (rule.measure != CheckMeasure.number || number == null) continue;
      switch (CheckNumberReader.of(number).problem) {
        case null:
          break;
        case CheckPatternProblem.ranOut:
          block = CheckBlock.slowPattern;
        case _:
          return CheckBlock.pattern;
      }
    }
    return block;
  }

  /// Texts folded for a "containing" filter, by text: the folding depends on
  /// the text alone, so one memo serves every set, rule and period. Bounded
  /// by the characters it holds as well as by its count: the filter reads a
  /// text whole, and a repeating event hands every one of its occurrences
  /// the same long description.
  static final LruCache<String, String> _foldedTexts = LruCache(
    maxSize: CheckMetrics.foldedTextCacheSize,
    maxWeight: CheckMetrics.foldedTextCacheChars,
    weigh: (folded) => folded.length,
  );

  /// The folded-text memo's entries and characters: the seam that proves a
  /// long text is folded once and the memo stays within its bound.
  @visibleForTesting
  static ({int length, int weight}) get foldedTextMemo =>
      (length: _foldedTexts.length, weight: _foldedTexts.weight);

  /// [text] folded for a filter, the whole of it (§4.4): the
  /// `CheckMetrics.scanMaxChars` cut is the number reader's alone. Every
  /// text is kept, a long one too, under the memo's bound by weight.
  static String _folded(String text) {
    final cached = _foldedTexts.get(text);
    if (cached != null) return cached;
    final folded = normalizeForSearch(text);
    _foldedTexts.put(text, folded);
    return folded;
  }

  /// The occurrences [rule] takes in [span], in day order: the stored
  /// category id admitted, the filter held by the title or that day's text
  /// (both folded). A pending one is planned, as a day after [today] is: it
  /// is still to come (H keeps it out of the value, never out of the plan).
  static List<_Taken> _taken(
    CheckRule rule,
    DateRange span,
    CheckSampleSet set,
    DateTime today,
  ) {
    final needle = rule.contains.isEmpty
        ? null
        : normalizeForSearch(rule.contains);
    final taken = <_Taken>[];
    for (
      var day = span.start;
      !day.isAfter(span.end);
      day = DateTime.utc(day.year, day.month, day.day + 1)
    ) {
      for (final sample in set.on(day)) {
        final event = set.events[sample.eventId];
        if (event == null) continue;
        if (!CategoryAllowlist.admits(event, rule.categoryIds)) continue;
        if (needle != null &&
            !set.foldedTitleOf(event).contains(needle) &&
            !_folded(set.textFor(event, day) ?? '').contains(needle)) {
          continue;
        }
        final kind = sample.pending || day.isAfter(today)
            ? _Kind.planned
            : sample.missed && event.tracksPresence
            ? _Kind.missed
            : _Kind.happened;
        taken.add((sample: sample, event: event, kind: kind));
      }
    }
    return taken;
  }

  static int _minutes(CalendarEvent event, CheckSampleSet set) =>
      CalendarReportBuilder.minutesOf(
        event,
        set.profiles[set.categoryOf[event.id] ?? event.categoryId] ??
            EffectiveProfile.unprofiled,
      );

  /// Whether the rule's value can only grow as the period runs on.
  static bool _grows(CheckRule rule) =>
      rule.measure != CheckMeasure.number ||
      switch (rule.number?.use) {
        CheckNumberUse.total ||
        CheckNumberUse.highest ||
        CheckNumberUse.timesAtLeast ||
        CheckNumberUse.timesAtMost => true,
        _ => false,
      };

  static bool _shrinks(CheckRule rule) =>
      rule.measure == CheckMeasure.number &&
      rule.number?.use == CheckNumberUse.lowest;

  /// [rule]'s value and planned figure over [taken] (§4.4, §4.5), and
  /// whether today already has a happened occurrence.
  static ({num? value, num? planned, bool todayCounted}) _figures(
    CheckRule rule,
    List<_Taken> taken,
    CheckSampleSet set,
    DateTime today,
  ) {
    Iterable<_Taken> of(_Kind kind) => taken.where((t) => t.kind == kind);
    final happened = of(_Kind.happened);
    final planned = of(_Kind.planned);
    final todayCounted = happened.any((t) => t.sample.day == today);
    num? value;
    num? ahead;
    switch (rule.measure) {
      case CheckMeasure.times:
        value = happened.length;
        ahead = planned.length;
      case CheckMeasure.days:
        final counted = {for (final t in happened) t.sample.day};
        value = counted.length;
        // Today's pending occurrence adds no day that is already counted.
        ahead = {
          for (final t in planned) t.sample.day,
        }.difference(counted).length;
      case CheckMeasure.minutes:
      case CheckMeasure.hours:
        final hours = rule.measure == CheckMeasure.hours;
        num total(Iterable<_Taken> rows) {
          final minutes = rows.fold<int>(
            0,
            (s, t) => s + _minutes(t.event, set),
          );
          return hours ? minutes / Duration.minutesPerHour : minutes;
        }
        value = total(happened);
        ahead = total(planned);
      case CheckMeasure.missed:
        value = of(_Kind.missed).length;
      case CheckMeasure.tasks:
        value = _tasks(taken, set).fold<int>(0, (s, n) => s + (n ?? 0));
      case CheckMeasure.number:
        final reader = CheckNumberReader.of(rule.number!);
        List<num> valuesOf(Iterable<_Taken> rows) => [
          for (final t in rows)
            ?reader.valueOf(set.textFor(t.event, t.sample.day)),
        ];
        final number = rule.number!;
        value = _use(number, valuesOf(happened));
        ahead = switch (number.use) {
          CheckNumberUse.total ||
          CheckNumberUse.timesAtLeast ||
          CheckNumberUse.timesAtMost => _use(number, valuesOf(planned)),
          _ => null,
        };
    }
    return (value: value, planned: ahead, todayCounted: todayCounted);
  }

  /// Ticked boxes per taken occurrence, by the Report's rule (`foldTotals`):
  /// an event with a text per day counts each counted day's text, any other
  /// its description once per period; missed days included.
  static List<int?> _tasks(List<_Taken> taken, CheckSampleSet set) {
    final shared = <String>{};
    return [
      for (final t in taken)
        if (t.kind == _Kind.planned)
          null
        else if (OccurrenceDescriptions.appliesTo(t.event))
          countTasks(set.textFor(t.event, t.sample.day))?.ticked
        else if (shared.add(t.event.id))
          countTasks(t.event.description)?.ticked
        else
          null,
    ];
  }

  static num? _use(CheckNumber number, List<num> values) {
    const tolerance = CheckRuleResult.tolerance;
    return switch (number.use) {
      CheckNumberUse.total => values.fold<num>(0, (s, v) => s + v),
      CheckNumberUse.average =>
        values.isEmpty
            ? null
            : values.fold<num>(0, (s, v) => s + v) / values.length,
      CheckNumberUse.highest => values.isEmpty ? null : values.reduce(math.max),
      CheckNumberUse.lowest => values.isEmpty ? null : values.reduce(math.min),
      CheckNumberUse.timesAtLeast =>
        values.where((v) => v >= number.threshold - tolerance).length,
      CheckNumberUse.timesAtMost =>
        values.where((v) => v <= number.threshold + tolerance).length,
    };
  }

  /// [check]'s verdict over the period [span] as of [today] (§4.6). The
  /// period is excused when it holds one of the check's left-out days;
  /// [excusedStarts] is `CalendarCheckPeriods.excusedStartsOf` of them, which
  /// a caller judging many periods of one check resolves once and passes.
  static CheckPeriodResult judge(
    CalendarCheck check,
    DateRange span,
    CheckSampleSet set, {
    required DateTime today,
    Set<DateTime>? excusedStarts,
  }) {
    final closed = span.end.isBefore(today);
    final future = span.start.isAfter(today);
    final running = !closed && !future;
    final rules = <CheckRuleResult>[];
    for (final rule in check.rules) {
      final taken = _taken(rule, span, set, today);
      final (:value, :planned, :todayCounted) = _figures(
        rule,
        taken,
        set,
        today,
      );
      final CheckRuleState state;
      if (closed) {
        state = CheckRuleResult.meets(rule, value)
            ? CheckRuleState.satisfied
            : CheckRuleState.unsatisfied;
      } else if (future) {
        state = CheckRuleState.open;
      } else {
        state = _runningState(rule, value, span, today, todayCounted);
      }
      rules.add(
        CheckRuleResult(
          rule: rule,
          value: value,
          target: rule.target,
          planned: planned,
          state: state,
          behind:
              running &&
              state == CheckRuleState.open &&
              _isBehind(rule, value, span, today),
        ),
      );
    }
    final any = check.match == CheckMatch.any;
    CheckPeriodState state;
    var hint = CheckHint.none;
    if (future) {
      state = CheckPeriodState.future;
    } else if (closed) {
      final kept = any
          ? rules.any((r) => r.satisfied)
          : rules.every((r) => r.satisfied);
      state = kept ? CheckPeriodState.kept : CheckPeriodState.missed;
    } else {
      bool isLost(CheckRuleResult r) => r.state == CheckRuleState.lost;
      bool isSecured(CheckRuleResult r) => r.state == CheckRuleState.secured;
      final lost = any ? rules.every(isLost) : rules.any(isLost);
      final secured = any ? rules.any(isSecured) : rules.every(isSecured);
      state = lost
          ? CheckPeriodState.missed
          : secured
          ? CheckPeriodState.kept
          : CheckPeriodState.open;
      if (state == CheckPeriodState.open) hint = _hintOf(rules, any: any);
    }
    final excused =
        (excusedStarts ??
                CalendarCheckPeriods(
                  check.period,
                  weekStart: span.start.weekday,
                ).excusedStartsOf(check.excused))
            .contains(span.start);
    if (excused) {
      state = CheckPeriodState.excused;
      hint = CheckHint.none;
    }
    return CheckPeriodResult(
      start: span.start,
      end: span.end,
      state: state,
      running: running,
      hint: hint,
      rules: List.unmodifiable(rules),
      fraction: _fractionOf(rules, any: any),
    );
  }

  /// The running period's cell of §4.6's table. No value yet — an average,
  /// a highest or a lowest before anything is logged — is open whatever the
  /// comparison: J is about a closed period, and a value later in the
  /// period can still keep it.
  static CheckRuleState _runningState(
    CheckRule rule,
    num? value,
    DateRange span,
    DateTime today,
    bool todayCounted,
  ) {
    if (value == null) return CheckRuleState.open;
    final satisfied = CheckRuleResult.meets(rule, value);
    final atLeast = rule.comparison == CheckComparison.atLeast;
    if (_grows(rule)) {
      if (atLeast) {
        if (satisfied) return CheckRuleState.secured;
        if (rule.measure == CheckMeasure.days) {
          final left =
              CalendarCheckPeriods.dayCount(today, span.end) -
              (todayCounted ? 1 : 0);
          if (value + left < rule.target - CheckRuleResult.tolerance) {
            return CheckRuleState.lost;
          }
        }
        return CheckRuleState.open;
      }
      return satisfied ? CheckRuleState.open : CheckRuleState.lost;
    }
    if (_shrinks(rule)) {
      if (!atLeast && satisfied) return CheckRuleState.secured;
      if (atLeast && !satisfied) return CheckRuleState.lost;
    }
    return CheckRuleState.open;
  }

  /// Whether [rule]'s value adds up day by day, so a pace means something
  /// (AR): a highest is one occurrence's value, "at least n missed" is no
  /// target anyone works toward, and an average or a lowest never grows.
  /// The labels share it: only such a rule is told "N more by …".
  static bool addsUp(CheckRule rule) => switch (rule.measure) {
    CheckMeasure.missed => false,
    CheckMeasure.number => switch (rule.number?.use) {
      CheckNumberUse.total ||
      CheckNumberUse.timesAtLeast ||
      CheckNumberUse.timesAtMost => true,
      _ => false,
    },
    _ => true,
  };

  /// The goals' linear pace (§4.6, the Report's G1): an at-least rule that
  /// adds up, under target × elapsed ÷ days by more than the tolerance,
  /// today counted — read only once more than `goalBehindMinElapsed` of the
  /// period has elapsed, as the goals' insight reads it, and never in a
  /// period of one day, which would read "behind" from midnight until it is
  /// done.
  static bool _isBehind(
    CheckRule rule,
    num? value,
    DateRange span,
    DateTime today,
  ) {
    if (!addsUp(rule) || rule.comparison != CheckComparison.atLeast) {
      return false;
    }
    final days = CalendarCheckPeriods.dayCount(span.start, span.end);
    if (days <= 1) return false;
    final elapsed = CalendarCheckPeriods.dayCount(span.start, today);
    if (elapsed / days <= AnalyticsMetrics.goalBehindMinElapsed) return false;
    return (value ?? 0) <
        rule.target * elapsed / days - CheckRuleResult.tolerance;
  }

  /// The hint of an open running period, over the rules still open — a
  /// secured rule needs no hint and a lost one has none to give. On course:
  /// under `all`, every open at-least rule's planned figure reaches its
  /// target, and there is one; under `any`, one does. An open at-most rule
  /// cannot be secured before the close, so it never vetoes. Behind: under
  /// `all`, an open rule is behind; under `any`, every open rule is — so an
  /// open at-most, average or lowest rule, never behind, silences it (AR):
  /// that rule can still keep the period.
  static CheckHint _hintOf(List<CheckRuleResult> rules, {required bool any}) {
    final open = [
      for (final r in rules)
        if (r.state == CheckRuleState.open) r,
    ];
    final reaching = [
      for (final r in open)
        if (r.rule.comparison == CheckComparison.atLeast) r,
    ];
    bool onCourse(CheckRuleResult r) =>
        r.planned != null &&
        (r.value ?? 0) + r.planned! >= r.target - CheckRuleResult.tolerance;
    bool behind(CheckRuleResult r) => r.behind;
    if (any
        ? reaching.any(onCourse)
        : reaching.isNotEmpty && reaching.every(onCourse)) {
      return CheckHint.onCourse;
    }
    if (any ? open.isNotEmpty && open.every(behind) : open.any(behind)) {
      return CheckHint.behind;
    }
    return CheckHint.none;
  }

  static double _fractionOf(List<CheckRuleResult> rules, {required bool any}) {
    if (rules.isEmpty) return 0;
    if (rules.length == 1) return rules.single.fraction;
    if (any) return rules.map((r) => r.fraction).reduce(math.max);
    return rules.where((r) => r.satisfied).length / rules.length;
  }

  /// Kept periods in a row back from now (O), over [newestFirst]: kept and
  /// a secured running period add one, a missed one ends it (a lost running
  /// period at 0), open, excused and future periods are passed over. Reads
  /// [newestFirst] only as far as the end, so a lazy history stops there.
  static int streakOf(Iterable<CheckPeriodResult> newestFirst) {
    var streak = 0;
    for (final period in newestFirst) {
      switch (period.state) {
        case CheckPeriodState.kept:
          streak++;
        case CheckPeriodState.missed:
          return streak;
        case CheckPeriodState.open:
        case CheckPeriodState.excused:
        case CheckPeriodState.future:
          continue;
      }
    }
    return streak;
  }

  /// The longest run [streakOf] would count anywhere in [oldestFirst].
  static int bestStreakOf(Iterable<CheckPeriodResult> oldestFirst) {
    var run = 0;
    var best = 0;
    for (final period in oldestFirst) {
      if (period.state == CheckPeriodState.kept) {
        run++;
        if (run > best) best = run;
      } else if (period.state == CheckPeriodState.missed) {
        run = 0;
      }
    }
    return best;
  }

  /// kept ÷ (kept + missed) over the decided periods of [periods], or null
  /// with none decided.
  static double? shareKept(Iterable<CheckPeriodResult> periods) {
    var kept = 0;
    var missed = 0;
    for (final period in periods) {
      if (period.state == CheckPeriodState.kept) kept++;
      if (period.state == CheckPeriodState.missed) missed++;
    }
    return kept + missed == 0 ? null : kept / (kept + missed);
  }

  /// What [check]'s rules took in [span] (§4.6, Evidence): per rule its
  /// result and every occurrence, counted or planned, with what it added.
  static CheckEvidence evidence(
    CalendarCheck check,
    DateRange span,
    CheckSampleSet set, {
    required DateTime today,
  }) {
    final period = judge(check, span, set, today: today);
    return CheckEvidence(
      period: period,
      rules: [
        for (final (i, rule) in check.rules.indexed)
          CheckRuleEvidence(
            result: period.rules[i],
            rows: _rowsOf(rule, _taken(rule, span, set, today), set),
          ),
      ],
    );
  }

  /// A number rule's preview (§4.5, BA): the newest [rows] happened
  /// occurrences of [rule]'s categories and filter in [span] whose text
  /// gives a value, newest first, how many gave one, how many texts the
  /// pattern ran out on and how many it read (BU). Every happened
  /// occurrence is read, as a probe
  /// (AY): a pattern spent this session is read like any other, and no
  /// text it runs out on here counts towards spending it — so the sheet
  /// can see a fixed pattern read clean, and a draft typed there spends
  /// nothing. Empty for a rule with no number or a number whose shape is
  /// refused.
  static CheckPreview preview(
    CheckRule rule,
    DateRange span,
    CheckSampleSet set, {
    required DateTime today,
    required int rows,
  }) {
    final number = rule.number;
    if (number == null) return CheckPreview.empty;
    final reader = CheckNumberReader.of(number);
    final problem = reader.problem;
    if (problem != null && problem != CheckPatternProblem.ranOut) {
      return CheckPreview.empty;
    }
    final shown = <CheckPreviewRow>[];
    var found = 0;
    var ranOut = 0;
    var textsRead = 0;
    for (final t in _taken(rule, span, set, today).reversed) {
      if (t.kind != _Kind.happened) continue;
      final text = set.textFor(t.event, t.sample.day);
      if (text != null && text.isNotEmpty) textsRead++;
      final reading = reader.read(text, always: true);
      if (reading.ranOut) ranOut++;
      final value = reading.value;
      if (value == null) continue;
      found++;
      if (shown.length < rows) {
        shown.add(
          CheckPreviewRow(
            day: t.sample.day,
            eventId: t.event.id,
            title: t.event.title,
            value: value,
          ),
        );
      }
    }
    return CheckPreview(
      rows: List.unmodifiable(shown),
      found: found,
      ranOut: ranOut,
      textsRead: textsRead,
    );
  }

  static List<CheckEvidenceRow> _rowsOf(
    CheckRule rule,
    List<_Taken> taken,
    CheckSampleSet set,
  ) {
    final ticked = rule.measure == CheckMeasure.tasks
        ? _tasks(taken, set)
        : null;
    final reader = rule.measure == CheckMeasure.number
        ? CheckNumberReader.of(rule.number!)
        : null;
    final plansNumber = switch (rule.number?.use) {
      CheckNumberUse.total ||
      CheckNumberUse.timesAtLeast ||
      CheckNumberUse.timesAtMost => true,
      _ => false,
    };
    // A day's 1 goes to its first counted occurrence, and a planned day
    // that is already counted adds none: the rows add up to the figures.
    final counted = {
      for (final t in taken)
        if (t.kind == _Kind.happened) t.sample.day,
    };
    final countedSeen = <DateTime>{};
    final plannedSeen = <DateTime>{};
    final rows = <CheckEvidenceRow>[];
    for (final (i, t) in taken.indexed) {
      final missed = t.kind == _Kind.missed;
      final planned = t.kind == _Kind.planned;
      final value = reader?.valueOf(set.textFor(t.event, t.sample.day));
      final day = t.sample.day;
      final num? added = switch (rule.measure) {
        CheckMeasure.times => missed ? null : 1,
        CheckMeasure.days =>
          missed
              ? null
              : planned
              ? (!counted.contains(day) && plannedSeen.add(day) ? 1 : 0)
              : (countedSeen.add(day) ? 1 : 0),
        CheckMeasure.minutes => missed ? null : _minutes(t.event, set),
        CheckMeasure.hours =>
          missed ? null : _minutes(t.event, set) / Duration.minutesPerHour,
        CheckMeasure.missed => missed ? 1 : null,
        CheckMeasure.tasks => ticked?[i],
        CheckMeasure.number =>
          missed || (planned && !plansNumber) ? null : value,
      };
      rows.add(
        CheckEvidenceRow(
          day: t.sample.day,
          eventId: t.event.id,
          title: t.event.title,
          added: added,
          missed: missed,
          planned: planned,
          noValue: reader != null && t.kind == _Kind.happened && value == null,
        ),
      );
    }
    return rows;
  }
}
