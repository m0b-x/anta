import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../constants/calendar_categories.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../constants/report_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_category.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../models/date_range.dart';
import 'calendar_check_evaluator.dart';
import 'calendar_check_notice_planner.dart';
import 'calendar_check_periods.dart';
import 'calendar_check_row_state.dart';
import 'calendar_check_rule_problem.dart';
import 'report_labels.dart';

/// The one place a check becomes words (`docs/calendar-checks-roadmap.md`
/// §4.13): the Checks page, a check's page, the sheets' read-backs and the
/// notifications read it, so nothing is retyped. Built once per build from
/// the locale's strings and the user's own categories; it holds its
/// formatters, reads no clock and no facade, and imports no widget.
///
/// A phrase with a number in it is one message per language, the number
/// inside it ("at least 5 times", "cel puțin de 5 ori"), so each language
/// orders and inflects its own words; Dart only joins whole phrases with
/// [ReportLabels.separator] and binds every figure to its words, as the
/// Report does.
class CheckLabels {
  /// [categories] are the user's own, in the catalogue's order: a rule names
  /// them in that order and drops an id none of them carries (a deleted
  /// category, or a partner's).
  CheckLabels(this.l10n, {required Iterable<CalendarCategory> categories})
    : _rank = {},
      _names = {},
      _count = NumberFormat.decimalPattern(l10n.localeName),
      _decimal = NumberFormat(
        '#,##0.${'#' * CheckMetrics.targetDecimals}',
        l10n.localeName,
      ) {
    for (final category in categories) {
      _rank[category.id] = _rank.length;
      _names[category.id] = CalendarCategories.labelOf(category, l10n);
    }
  }

  /// The labels over the live catalogue's categories of mine — known and
  /// not a partner's, as the report service's default judges them: what the
  /// notification scheduler and the widgets build.
  factory CheckLabels.fromCatalogue(AppLocalizations l10n) => CheckLabels(
    l10n,
    categories: [
      for (final category in CalendarCategories.all)
        if (!category.fromPartner) category,
    ],
  );

  final AppLocalizations l10n;

  final Map<String, int> _rank;
  final Map<String, String> _names;
  final NumberFormat _count;
  final NumberFormat _decimal;

  // The end of a period in "more by …": a week's weekday, a month's or a
  // year's date; built on first use.
  late final DateFormat _weekday = DateFormat.EEEE(l10n.localeName);
  late final DateFormat _dayMonth = DateFormat.MMMd(l10n.localeName);
  late final DateFormat _dayMonthYear = DateFormat.yMMMd(l10n.localeName);

  static const String _noBreak = ' ';

  /// The shortest run a caption calls a streak (pages §2.5): one kept
  /// period in a row is the period itself.
  static const int _streakFrom = 2;

  /// A space after a figure, or between a word and the figure it
  /// introduces — `ReportLabels`' rule, so a wrapped caption never strands
  /// a figure ("2 of 3", "limit 14").
  static final RegExp _numberSpace = RegExp(
    r'(?<=\d\.?) |(?<=[\p{L}.]) (?=\d)',
    unicode: true,
  );

  static String _bind(String text) => text.replaceAll(_numberSpace, _noBreak);

  /// [text] bound from its first figure to its end, and nowhere before it:
  /// "La fiecare [999 de zile]", "Every [2 weeks]". [_bind] also glues the
  /// word before the figure, and at Romanian 2.0 "La [fiecare 2 săptămâni]"
  /// is wider than the Repeats row's stacked value, which Flutter then
  /// breaks inside a word ("săpt / ămâni").
  static String _bindFromFigure(String text) {
    final figure = text.indexOf(_digit);
    return figure < 0
        ? text
        : text.substring(0, figure) +
              text.substring(figure).replaceAll(' ', _noBreak);
  }

  static final RegExp _digit = RegExp(r'\d');

  /// The streak phrase as one piece: "11 in a row" wraps whole, never as
  /// "11 in a / row". Every space of it is bound, here and not in
  /// `reportGoalStreak`, which the Report shares.
  String _streak(int count) =>
      l10n.reportGoalStreak(count).replaceAll(' ', _noBreak);

  static String _join(Iterable<String> parts) =>
      parts.map(_bind).join(ReportLabels.separator);

  static String _upperFirst(String phrase) => phrase.isEmpty
      ? phrase
      : '${phrase[0].toUpperCase()}${phrase.substring(1)}';

  static int _eights(int n) => int.parse(ReportMetrics.goalTemplateDigit * n);

  // ---------------------------------------------------------------------
  // A. – E. A rule's sentence.

  /// A rule's categories: "Cardio", "Cardio, Running", "Cardio, Running
  /// +2"; none picked reads "Every category", every one gone "Needs a
  /// category".
  String categories(CheckRule rule) {
    if (rule.categoryIds.isEmpty) return l10n.calendarCheckEveryCategory;
    final live = [
      for (final id in rule.categoryIds)
        if (_rank.containsKey(id)) id,
    ]..sort((a, b) => _rank[a]!.compareTo(_rank[b]!));
    if (live.isEmpty) return l10n.calendarCheckNeedsCategory;
    final names = live.take(2).map((id) => _names[id]!).join(', ');
    return live.length <= 2
        ? names
        : l10n.calendarCheckCategoriesMore(names, live.length - 2);
  }

  /// Whether every category [rule] names is gone — what blocks it (Z).
  bool needsCategory(CheckRule rule) =>
      rule.categoryIds.isNotEmpty && !rule.categoryIds.any(_rank.containsKey);

  /// The ids of [rule] a category still carries: what the category picker
  /// opens on, so its answer drops the gone ones (sheets R).
  Set<String> liveCategoryIds(CheckRule rule) => {
    for (final id in rule.categoryIds)
      if (_rank.containsKey(id)) id,
  };

  /// The rule sheet's Categories value (sheets R): [categories], then how
  /// many are gone — "Cardio · 1 deleted"; every one gone, the count alone.
  String categoriesValue(CheckRule rule) {
    final gone = rule.categoryIds.length - liveCategoryIds(rule).length;
    if (gone == 0) return categories(rule);
    final count = l10n.calendarCheckCategoriesGone(gone);
    if (needsCategory(rule)) return count;
    return '${categories(rule)}${ReportLabels.separator}$count';
  }

  /// What a rule counts and its target: "at least 5 times", "at most 1
  /// missed", "at least 2.5 h"; the text number "minutes, total · at least
  /// 150" or "minutes at least 30 · at least 5 times".
  String measure(CheckRule rule) => _join(_measureParts(rule));

  /// The period a check is judged over, after its measure: "a week",
  /// "every 2 weeks", a one-time check "by Mar 10, 2027". [until] is a
  /// one-time check's last day, which no shape carries; without it the
  /// timeframe reads "a period".
  String per(PeriodShape period, {DateTime? until}) {
    if (period.isCalendar) return l10n.calendarCheckPer(period.unit.name);
    if (period.isOnce) {
      return until == null
          ? l10n.calendarCheckPer(period.selectName)
          : l10n.calendarCheckPerBy(_dayMonthYear.format(until));
    }
    return l10n.calendarCheckPerEvery(period.every, period.unit.name);
  }

  /// A rule's text filter, clipped at [CheckMetrics.containsSentenceChars]
  /// (V): `containing “legs”`; null without one.
  String? filter(CheckRule rule) {
    final text = rule.contains.trim();
    if (text.isEmpty) return null;
    return l10n.calendarCheckContaining(_clip(text));
  }

  /// Counted in code points, so the cut never splits a surrogate pair.
  static String _clip(String text) {
    const max = CheckMetrics.containsSentenceChars;
    final runes = text.runes;
    if (runes.length <= max) return text;
    return '${String.fromCharCodes(runes.take(max))}…';
  }

  /// A rule's sentence as a list shows it (record §4.13): "Cardio · at
  /// least 5 times · containing “legs”".
  String sentence(CheckRule rule) =>
      _join([categories(rule), ..._measureParts(rule), ?filter(rule)]);

  /// A rule's sentence with the period, the filter last (sheets W): the
  /// read-back and a derived name — "Cardio, Running +2 · at least 5 times
  /// a week · containing “legs”", "Running · minutes, total · at least 150
  /// a week". [until] as [per] takes it.
  String sentenceWithPeriod(
    CheckRule rule,
    PeriodShape period, {
    DateTime? until,
  }) => _join([
    categories(rule),
    ..._measureParts(rule, period: period, until: until),
    ?filter(rule),
  ]);

  /// [sentenceWithPeriod] as a screen reader hears it (sheets §8): the same
  /// parts after a pause rather than the drawn dot — "Cardio, at least 5
  /// times a week, containing “legs”".
  String sentenceWithPeriodSpoken(
    CheckRule rule,
    PeriodShape period, {
    DateTime? until,
  }) => [
    categories(rule),
    ..._measureParts(rule, period: period, until: until),
    ?filter(rule),
  ].join(ReportLabels.spokenSeparator);

  /// A rule's sentence without its categories, as the editor's rule row
  /// captions it under them (sheets §2.3): "at least 5 times · containing
  /// "legs"".
  String ruleCaption(CheckRule rule) =>
      _join([..._measureParts(rule), ?filter(rule)]);

  List<String> _measureParts(
    CheckRule rule, {
    PeriodShape? period,
    DateTime? until,
  }) {
    final comparison = rule.comparison.name;
    final target = rule.target;
    final parts = switch (rule.measure) {
      CheckMeasure.times => [l10n.calendarCheckTimes(comparison, _int(target))],
      CheckMeasure.days => [l10n.calendarCheckDays(comparison, _int(target))],
      CheckMeasure.missed => [
        l10n.calendarCheckMissed(comparison, _int(target)),
      ],
      CheckMeasure.tasks => [l10n.calendarCheckTasks(comparison, _int(target))],
      CheckMeasure.hours || CheckMeasure.minutes => [
        l10n.calendarCheckAmount(comparison, figure(rule, target)),
      ],
      CheckMeasure.number => _numberParts(rule),
    };
    if (period == null) return parts;
    return [
      ...parts.take(parts.length - 1),
      l10n.calendarCheckWithPeriod(parts.last, per(period, until: until)),
    ];
  }

  List<String> _numberParts(CheckRule rule) {
    final number = rule.number ?? const CheckNumber();
    final comparison = rule.comparison.name;
    return switch (number.use) {
      CheckNumberUse.timesAtLeast || CheckNumberUse.timesAtMost => [
        numberPart(number),
        l10n.calendarCheckTimes(comparison, _int(rule.target)),
      ],
      _ => [
        numberPart(number),
        l10n.calendarCheckAmount(comparison, _decimal.format(rule.target)),
      ],
    };
  }

  /// The number's own part of a rule's sentence, which the rule sheet's
  /// Number row shows as its value (sheets N): "minutes, total", "minutes
  /// at least 30", in pattern mode "pattern, total". One definition, so the
  /// row and the sentence never disagree.
  String numberPart(CheckNumber number) {
    final label = switch (number.mode) {
      CheckNumberMode.pattern => l10n.calendarCheckNumberPatternName,
      CheckNumberMode.label =>
        number.key.trim().isEmpty
            ? l10n.calendarCheckMeasureNumber
            : number.key.trim(),
    };
    return switch (number.use) {
      CheckNumberUse.timesAtLeast ||
      CheckNumberUse.timesAtMost => l10n.calendarCheckNumberThreshold(
        label,
        number.use == CheckNumberUse.timesAtMost
            ? CheckComparison.atMost.name
            : CheckComparison.atLeast.name,
        _decimal.format(number.threshold),
      ),
      _ => l10n.calendarCheckNumberUse(label, number.use.name),
    };
  }

  // ---------------------------------------------------------------------
  // F. Names.

  /// The name a check reads from its rules: the first rule's sentence with
  /// the period, then how many rules more — "Cardio · at least 5 times a
  /// week", "Cardio · at least 5 times a week · +1 rule".
  ///
  /// A first rule that names no category, or whose every category is gone,
  /// is named without the categories' words and with a capital — "At least
  /// 3 times a week" (BE): the caption already says "Needs a category", and
  /// the rule is what tells two checks apart.
  String derivedName(CalendarCheck check) {
    if (check.rules.isEmpty) return l10n.calendarCheckUnnamed;
    final rule = check.rules.first;
    final shape = check.shape;
    final first = rule.categoryIds.isEmpty || needsCategory(rule)
        ? _upperFirst(
            _join([
              ..._measureParts(rule, period: shape, until: check.endDay),
              ?filter(rule),
            ]),
          )
        : sentenceWithPeriod(rule, shape, until: check.endDay);
    final more = check.rules.length - 1;
    if (more == 0) return first;
    return '$first${ReportLabels.separator}'
        '${_bind(l10n.calendarCheckMoreRules(more))}';
  }

  /// What a check is called: its own name, else [derivedName]; a check this
  /// build cannot read and that has no name reads "Check", since its rules
  /// are placeholders.
  String displayName(CalendarCheck check) {
    final own = check.name.trim();
    if (own.isNotEmpty) return own;
    if (!check.isReadable) return l10n.calendarCheckUnnamed;
    return derivedName(check);
  }

  // ---------------------------------------------------------------------
  // G., L. State words and group labels.

  /// The word for a row's [state]: "Kept", "Missed", "Open", "On course",
  /// "Behind", "Not counted", "Paused", "Needs a category", "This pattern
  /// cannot be read", "This pattern takes too long on your events", "Made by
  /// a newer version", "Ended". A section label writes it
  /// in its own capitals.
  String stateWord(CheckRowState state) => switch (state) {
    CheckRowState.kept => l10n.calendarCheckStateKept,
    CheckRowState.missed => l10n.reportGoalMissed,
    CheckRowState.open => l10n.calendarCheckStateOpen,
    CheckRowState.onCourse => l10n.calendarCheckStateOnCourse,
    CheckRowState.behind => l10n.calendarCheckStateBehind,
    CheckRowState.notCounted => l10n.calendarCheckStateNotCounted,
    CheckRowState.paused => l10n.calendarCheckStatePaused,
    CheckRowState.needsCategory => l10n.calendarCheckNeedsCategory,
    CheckRowState.badPattern => l10n.calendarCheckPatternInvalid,
    CheckRowState.slowPattern => l10n.calendarCheckPatternRanOut,
    CheckRowState.newerVersion => l10n.calendarCheckNewerVersion,
    CheckRowState.ended => l10n.calendarCheckStateEnded,
  };

  /// What is wrong with a rule judged per [period], in the words the rule
  /// sheet's read-back and the editor's rule row both show (record BB):
  /// "Needs a category", "Choose the number to read", "A week has only 7
  /// days"; over a custom or one-time period, "This period has only 14
  /// days".
  String ruleProblem(CheckRuleProblem problem, PeriodShape period) =>
      switch (problem) {
        CheckRuleProblem.needsCategory => l10n.calendarCheckNeedsCategory,
        CheckRuleProblem.numberMissing => l10n.calendarCheckNumberMissing,
        CheckRuleProblem.labelEmpty => l10n.calendarCheckLabelEmpty,
        CheckRuleProblem.patternEmpty => l10n.calendarCheckPatternEmpty,
        CheckRuleProblem.patternTooLong => l10n.calendarCheckPatternTooLong(
          CheckMetrics.patternMaxLength,
        ),
        CheckRuleProblem.patternInvalid => l10n.calendarCheckPatternInvalid,
        CheckRuleProblem.patternTooSlow => l10n.calendarCheckPatternTooSlow,
        CheckRuleProblem.patternRanOut => l10n.calendarCheckPatternRanOut,
        CheckRuleProblem.targetEmpty => l10n.calendarCheckTargetEmpty,
        CheckRuleProblem.atLeastZero => l10n.calendarCheckAtLeastZero,
        CheckRuleProblem.daysTooMany =>
          period.isCalendar
              ? l10n.calendarCheckDaysTooMany(period.unit.name)
              : l10n.calendarCheckDaysTooManyIn(period.mostDays),
      };

  /// The Checks page's group of the checks judged per [period]: "Every
  /// week".
  String periodGroup(TargetPeriod period) => switch (period) {
    TargetPeriod.day => l10n.calendarCheckEveryDay,
    TargetPeriod.week => l10n.calendarCheckEveryWeek,
    TargetPeriod.month => l10n.calendarCheckEveryMonth,
    TargetPeriod.year => l10n.calendarCheckEveryYear,
  };

  /// The Checks page's group after the paused checks, the ones whose last
  /// day has passed (FB): "Ended".
  String get endedGroup => l10n.calendarCheckEndedSection;

  /// The Checks page's paused checks: "Paused".
  String get pausedGroup => l10n.calendarCheckPausedSection;

  /// The Checks page's group of the checks judged over a length of their
  /// own, after Every year: "Custom periods".
  String get customGroup => l10n.calendarCheckCustomSection;

  /// The Checks page's group of the checks judged once: "One-time".
  String get onceGroup => l10n.calendarCheckOnceSection;

  /// The heading of a custom shape's period list on a check's page (the
  /// look's L), where a weekly check's page heads its years: "Periods".
  String get periodsHeading => l10n.calendarCheckPeriodsSection;

  // ---------------------------------------------------------------------
  // H. Figures.

  /// A value or a target of [rule] in its measure's words: counts whole
  /// with the locale's grouping ("1,200"), hours "2.5 h", minutes "150
  /// min", the text number with at most [CheckMetrics.targetDecimals]
  /// decimals ("12.25", de "12,25").
  String figure(CheckRule rule, num value) {
    if (_counted(rule)) return _count.format(_int(value));
    return switch (rule.measure) {
      CheckMeasure.hours => l10n.reportHours(_decimal.format(value)),
      CheckMeasure.minutes => l10n.eventDurationMinutes(_int(value)),
      _ => _decimal.format(value),
    };
  }

  /// One rule's progress over a period: "3 of 5", "2.5 h of 5 h"; an
  /// at-most rule its value and its limit, "2 · limit 1". No value yet
  /// reads the dash.
  String progress(CheckRuleResult result) =>
      _join(_progress(result.rule, result.value, result.target));

  static int _int(num value) => value.round();

  /// Whether [rule]'s figures are whole counts.
  static bool _counted(CheckRule rule) => switch (rule.measure) {
    CheckMeasure.times ||
    CheckMeasure.days ||
    CheckMeasure.missed ||
    CheckMeasure.tasks => true,
    CheckMeasure.number => switch (rule.number?.use) {
      CheckNumberUse.timesAtLeast || CheckNumberUse.timesAtMost => true,
      _ => false,
    },
    CheckMeasure.hours || CheckMeasure.minutes => false,
  };

  String _value(CheckRule rule, num? value) =>
      value == null ? ReportLabels.nothing : figure(rule, value);

  List<String> _progress(
    CheckRule rule,
    num? value,
    num target, {
    bool spoken = false,
  }) {
    final sayUnit = spoken && _counted(rule);
    if (rule.comparison == CheckComparison.atMost) {
      return [
        if (sayUnit && value != null)
          l10n.calendarCheckSpokenCount(_int(value), _spokenUnit(rule).name)
        else
          _value(rule, value),
        l10n.calendarCheckLimit(figure(rule, target)),
      ];
    }
    if (sayUnit) {
      return [
        l10n.calendarCheckSpokenOf(
          _value(rule, value),
          _int(target),
          _spokenUnit(rule).name,
        ),
      ];
    }
    return [l10n.reportOfTotal(_value(rule, value), figure(rule, target))];
  }

  /// The unit a counted [rule]'s figure is said in: the text number's two
  /// "times" uses count times.
  static CheckMeasure _spokenUnit(CheckRule rule) =>
      rule.measure == CheckMeasure.number ? CheckMeasure.times : rule.measure;

  /// "2 more by Sunday", "2.5 h more by Dec 31", "one more today". A count
  /// from [CheckMetrics.groupedFrom] on is written as an amount, grouped
  /// ("1,197 more by Sunday"): the count's key is the Report's and writes
  /// it bare, and the two say a count past one in the same words. Only a
  /// calendar week's end is a weekday (FC): a custom or one-time period can
  /// run past the next same-named day, so it names its date.
  String _more(
    CheckRule rule,
    PeriodShape period,
    num amount,
    DateTime end, {
    required bool lastDay,
  }) {
    final today = lastDay || period == TargetPeriod.day;
    final counted = _counted(rule);
    final left = counted ? amount.ceil() : amount;
    final bare = counted && left < CheckMetrics.groupedFrom;
    if (today) {
      return bare
          ? l10n.reportGoalMoreToday(left.toInt())
          : l10n.reportGoalAmountMoreToday(figure(rule, left));
    }
    final day = period == TargetPeriod.week
        ? _weekday.format(end)
        : _dayMonth.format(end);
    return bare
        ? l10n.reportGoalMoreBy(left.toInt(), day)
        : l10n.reportGoalAmountMoreBy(figure(rule, left), day);
  }

  // ---------------------------------------------------------------------
  // I., J., M. The row's caption, its templates and its spoken label.

  /// A check row's caption on the Checks page (the pages spec §2.5) for
  /// [summary] over [timeframe]: "3 of 5 · 2 more by Sunday · 4 in a row",
  /// "Kept · done for the week", "Kept 3 of 4 days · today open", "Counts
  /// from Mar 3", "Paused · Missed · 3 of 5", "Needs a category". [today]
  /// is date-only UTC.
  ///
  /// A check that has ended, over a timeframe that lists none of its
  /// periods, says when it ended — "Ended Mar 14, 2027" — and a one-time
  /// one its verdict, "Kept · 60 of 60" (FE); neither is prefixed "Paused",
  /// since Ended outranks it (FB).
  String caption(
    CheckSummary summary,
    CheckTimeframe timeframe, {
    required DateTime today,
  }) {
    final form = CheckTimeframe.formOf(summary.check.shape, timeframe.scale);
    final state = checkRowStateOf(summary, form);
    final block = _blockWord(state);
    if (block != null) return block;
    final ended = _endedFacts(summary, spoken: false);
    if (ended != null) return _join(ended);
    final paused = !summary.check.enabled;
    return _join([
      if (paused) stateWord(CheckRowState.paused),
      ..._body(summary, form, timeframe, today, spoken: false, word: true),
      if (!paused && summary.streak >= _streakFrom) _streak(summary.streak),
    ]);
  }

  /// What a screen reader hears for a check row (the pages spec §7.2):
  /// "{name}. {state}: {caption}", the units said and the marks summed —
  /// "Cardio · at least 5 times a week. Open: 3 of 5 times, 2 more by
  /// Sunday, 4 weeks in a row." / "Stretch. This week: 2 days kept, 1
  /// missed, today open, 3 to come." A check that has ended, where
  /// [caption] says so: "Cardio. Ended March 14, 2027." / "Cardio. Ended.
  /// Kept: 60 of 60 times."
  String spoken(
    CheckSummary summary,
    CheckTimeframe timeframe, {
    required DateTime today,
  }) {
    final check = summary.check;
    final name = displayName(check);
    final shape = check.shape;
    final form = CheckTimeframe.formOf(shape, timeframe.scale);
    final state = checkRowStateOf(summary, form);
    final block = _blockWord(state);
    if (block != null) return '$name. $block.';
    final ended = _endedFacts(summary, spoken: true);
    if (ended != null) return '$name. ${ended.join('. ')}.';
    final paused = !check.enabled;
    // A strip is said by its timeframe ("This week: 2 days kept, … today
    // open"), where its glyph's word would repeat the open tail.
    final String? lead = paused
        ? stateWord(CheckRowState.paused)
        : form != CheckRowForm.onePeriod
        ? summary.periods.any((p) => p.running)
              ? l10n.calendarCheckSpokenThis(timeframe.scale.period.name)
              : null
        : state == null
        ? null
        : stateWord(state);
    final facts = [
      ..._body(summary, form, timeframe, today, spoken: true, word: paused),
      if (!paused && summary.streak >= _streakFrom)
        l10n.reportGoalStreakSpoken(summary.streak, shape.selectName),
    ].join(ReportLabels.spokenSeparator);
    final text = lead == null
        ? facts
        : facts.isEmpty
        ? lead
        : '$lead: $facts';
    return text.isEmpty ? '$name.' : '$name. $text.';
  }

  String? _blockWord(CheckRowState? state) => switch (state) {
    CheckRowState.needsCategory ||
    CheckRowState.badPattern ||
    CheckRowState.slowPattern ||
    CheckRowState.newerVersion => stateWord(state!),
    _ => null,
  };

  /// What a row says of a check that has ended over a timeframe holding none
  /// of its periods, null otherwise: a one-time check its judged period's
  /// verdict (FE) — "Kept · 60 of 60", spoken "Ended", "Kept: 60 of 60
  /// times" — any other the day it ended, "Ended Mar 14, 2027", spoken in
  /// the long date.
  List<String>? _endedFacts(CheckSummary summary, {required bool spoken}) {
    if (!summary.ended || summary.periods.isNotEmpty) return null;
    final check = summary.check;
    final focus = summary.focus;
    if (check.once && focus != null) {
      final result = focus.rules.isEmpty ? null : focus.rules.first;
      final state = checkPeriodRowState(focus);
      final facts = _periodFacts(
        state,
        check,
        running: false,
        value: result?.value,
        target: result?.target ?? 0,
        satisfied: focus.rules.where(_met).length,
        end: focus.end,
        lastDay: false,
        spoken: spoken,
        word: !spoken,
      );
      if (!spoken) return facts;
      return [
        l10n.calendarCheckStateEnded,
        '${stateWord(state)}: ${facts.join(ReportLabels.spokenSeparator)}',
      ];
    }
    final until = summary.until;
    if (until == null) return [l10n.calendarCheckStateEnded];
    return [
      l10n.calendarCheckEndedOn(
        spoken ? longDate(until) : _dayMonthYear.format(until),
      ),
    ];
  }

  /// The caption's facts without a paused prefix and without the streak.
  /// [word] keeps a one-period row's state word, which a spoken label says
  /// once, before its colon.
  List<String> _body(
    CheckSummary summary,
    CheckRowForm form,
    CheckTimeframe timeframe,
    DateTime today, {
    required bool spoken,
    required bool word,
  }) {
    final focus = summary.focus;
    if (summary.periods.isEmpty || focus == null) {
      final since = summary.since;
      return [if (since != null) _countsFrom(since, timeframe)];
    }
    final check = summary.check;
    if (form == CheckRowForm.onePeriod) {
      final result = focus.rules.isEmpty ? null : focus.rules.first;
      return _periodFacts(
        checkPeriodRowState(focus),
        check,
        running: focus.running,
        value: result?.value,
        target: result?.target ?? 0,
        planned: result == null ? null : _plannedUpToTarget(result),
        satisfied: focus.rules.where(_met).length,
        end: focus.end,
        lastDay: focus.end == today,
        spoken: spoken,
        word: word,
      );
    }
    final running = summary.periods.any((p) => p.running);
    if (spoken) {
      final ahead = summary.periods
          .where((p) => p.state == CheckPeriodState.future)
          .length;
      final period = check.shape.selectName;
      return [
        l10n.calendarCheckSpokenKept(summary.kept, period),
        if (summary.missed > 0)
          l10n.calendarCheckSpokenMissed(summary.missed, period),
        if (summary.excused > 0)
          l10n.calendarCheckSpokenNotCounted(summary.excused, period),
        if (running && summary.open > 0) l10n.calendarCheckOpenTail(period),
        if (ahead > 0) l10n.calendarCheckSpokenToCome(ahead),
      ];
    }
    return _marksFacts(
      check.shape,
      kept: summary.kept,
      decided: summary.kept + summary.missed,
      open: running && summary.open > 0,
    );
  }

  /// What "On course" adds to the value: what is planned, up to an at-least
  /// rule's target — "10 of 10 planned" where 31 are, since a plan past the
  /// target adds nothing to the verdict, and the templates are sized at the
  /// target's width. An at-most rule's figure is left as it is.
  static num? _plannedUpToTarget(CheckRuleResult result) {
    final planned = result.planned;
    if (planned == null || result.rule.comparison != CheckComparison.atLeast) {
      return planned;
    }
    return math.min(planned, result.target - (result.value ?? 0));
  }

  static bool _met(CheckRuleResult result) =>
      result.state == CheckRuleState.satisfied ||
      result.state == CheckRuleState.secured;

  /// One period's facts in [state], from plain numbers so the caption and
  /// its templates are one sentence: the state word first where the row
  /// shows one, then the progress — "Behind · 1 of 5", "3 of 5 · 2 more by
  /// Sunday", "On course · 5 of 5 planned", "Missed · 2 · limit 1".
  List<String> _periodFacts(
    CheckRowState state,
    CalendarCheck check, {
    required bool running,
    required num? value,
    required num target,
    num? planned,
    required int satisfied,
    required DateTime end,
    required bool lastDay,
    num? needed,
    bool spoken = false,
    bool word = true,
  }) {
    if (check.rules.length != 1 && !(state == CheckRowState.kept && running)) {
      return [
        if (word) stateWord(state),
        l10n.calendarCheckRulesOf(satisfied, check.rules.length),
      ];
    }
    return _ruleFacts(
      state,
      check.rules.first,
      check.shape,
      running: running,
      value: value,
      target: target,
      planned: planned,
      end: end,
      lastDay: lastDay,
      needed: needed,
      spoken: spoken,
      word: word,
    );
  }

  /// One rule's facts over one period of [period] in [state] — a one-rule
  /// check row's caption, and each rule row of a check's page, so the two
  /// say a rule's progress in one sentence.
  ///
  /// [ruleRow] says the facts are a rule row's of a check's page or its
  /// period sheet. A running period already kept says its count ("3 of 3
  /// · done for the week") rather than its word: the page shows the word
  /// beside the period's name and the glyph on the row, and the count
  /// nowhere else (CC). Every other state says its count first ("1 of 5 ·
  /// On course", "3 of 5 · Kept"), the way round the period row of the same
  /// period reads, so the page never says one period two ways; what is
  /// planned is the period sheet's to list, row by row.
  ///
  /// "N more by …" is said only of a rule whose value adds up
  /// ([CalendarCheckEvaluator.addsUp]): an average, a highest or "at least
  /// n missed" is not built toward one more at a time.
  List<String> _ruleFacts(
    CheckRowState state,
    CheckRule rule,
    PeriodShape period, {
    required bool running,
    required num? value,
    required num target,
    num? planned,
    required DateTime end,
    required bool lastDay,
    num? needed,
    bool spoken = false,
    bool word = true,
    bool ruleRow = false,
  }) {
    final said = [if (word && state != CheckRowState.open) stateWord(state)];
    if (state == CheckRowState.kept && running) {
      return [
        if (ruleRow)
          ..._progress(rule, value, target, spoken: spoken)
        else
          ...said,
        l10n.reportGoalDone(period.selectName),
      ];
    }
    final progress = _progress(rule, value, target, spoken: spoken);
    if (ruleRow && state != CheckRowState.open) return [...progress, ...said];
    if (state == CheckRowState.onCourse) {
      return [
        ...said,
        l10n.reportGoalPlanned(
          figure(rule, (value ?? 0) + (planned ?? 0)),
          figure(rule, target),
        ),
      ];
    }
    if (state != CheckRowState.open) return [...said, ...progress];
    final amount = needed ?? target - (value ?? 0);
    return [
      ...progress,
      if (rule.comparison == CheckComparison.atLeast &&
          CalendarCheckEvaluator.addsUp(rule) &&
          amount > CheckRuleResult.tolerance)
        _more(rule, period, amount, end, lastDay: lastDay),
    ];
  }

  /// A strip's facts: "Kept 3 of 4 days · today open"; nothing decided yet,
  /// the running period alone ("Today open") or, with none running, "Not
  /// counted".
  List<String> _marksFacts(
    PeriodShape period, {
    required int kept,
    required int decided,
    required bool open,
  }) {
    final tail = l10n.calendarCheckOpenTail(period.selectName);
    if (decided == 0) {
      return [open ? _upperFirst(tail) : stateWord(CheckRowState.notCounted)];
    }
    return [
      l10n.calendarCheckKeptOf(kept, decided, period.selectName),
      if (open) tail,
    ];
  }

  /// "Counts from Mar 3", the year said when it is not the timeframe's.
  String _countsFrom(DateTime since, CheckTimeframe timeframe) {
    final sameYear =
        since.year == timeframe.start.year && since.year == timeframe.end.year;
    final date = sameYear
        ? _dayMonth.format(since)
        : _dayMonthYear.format(since);
    return l10n.calendarCheckCountsFromDay(date);
  }

  /// Every caption [check]'s row can take over [timeframe] (the pages spec
  /// §2.5 "Templates"), from the code path [caption] takes: the rule's own
  /// target, the figures that vary in [ReportMetrics.goalTemplateDigit] —
  /// the amount still needed and "On course"'s figure at the target's digit
  /// count, a value one digit more — the streak as
  /// [ReportMetrics.goalTemplateStreak], the locale's widest weekday or
  /// short date for "by …". The row reserves the lines the widest of them
  /// wraps to, so its height never follows a value.
  ///
  /// [widest] picks the day of a list whose date in a format draws widest;
  /// by default the one with the most characters, the proxy a caller with
  /// no layout has. The Checks page hands in a measure of the drawn width
  /// (L1): "May 28" is wider than "Jan 28", and Romanian "miercuri" and
  /// "duminică" tie in characters.
  ///
  /// [block] is the check's block as the list sees it (`CheckSummary.block`,
  /// BC). A check stopped by what it is — every category gone, a pattern
  /// that cannot be read, a newer version — can show nothing but that word
  /// until it is edited, so it is sized over the word alone; a check with a
  /// custom pattern keeps the takes-too-long word among its other templates,
  /// since the session stops and releases it (AW) and the row must hold its
  /// height when that comes or goes. The target is the rule's own, as the
  /// caption writes it; only what varies is in 8s.
  List<String> captionTemplates(
    CalendarCheck check,
    CheckTimeframe timeframe, {
    required DateTime today,
    CheckBlock? block,
    DateTime Function(List<DateTime> days, DateFormat format)? widest,
  }) {
    final pick = widest ?? _longest;
    if (!check.isReadable ||
        check.rules.isEmpty ||
        block == CheckBlock.unreadable) {
      return [stateWord(CheckRowState.newerVersion)];
    }
    if (block == CheckBlock.needsCategory) {
      return [stateWord(CheckRowState.needsCategory)];
    }
    if (block == CheckBlock.pattern) {
      return [stateWord(CheckRowState.badPattern)];
    }
    final paused = !check.enabled;
    final holdsToday = timeframe.holdsToday(today);
    String line(List<String> facts, {bool streak = false}) => _join([
      if (paused) stateWord(CheckRowState.paused),
      ...facts,
      if (streak && holdsToday && !paused)
        _streak(ReportMetrics.goalTemplateStreak),
    ]);

    final shape = check.shape;
    final form = CheckTimeframe.formOf(shape, timeframe.scale);
    final templates = [
      if (check.rules.any(
        (r) =>
            r.measure == CheckMeasure.number &&
            r.number?.mode == CheckNumberMode.pattern,
      ))
        stateWord(CheckRowState.slowPattern),
      line([_longestCountsFrom(today, pick)]),
      // A check with a last day can end; its row then says when (a one-time
      // check its verdict, among the closed states below).
      if (check.endDay != null) _longestEndedOn(today, pick),
    ];
    if (form != CheckRowForm.onePeriod) {
      final most = _eights('${_mostPeriods(shape, timeframe)}'.length);
      List<String> marks(int decided, {required bool open}) =>
          _marksFacts(shape, kept: decided, decided: decided, open: open);
      return [
        ...templates,
        line(marks(0, open: false)),
        line(marks(most, open: false), streak: true),
        if (holdsToday) ...[
          line(marks(0, open: true), streak: true),
          line(marks(most, open: true), streak: true),
        ],
      ];
    }

    final running = holdsToday || _runsPast(shape, timeframe, today);
    final digits = check.rules
        .map((r) => '${r.target.abs().floor()}'.length)
        .reduce(math.max);
    // [_periodFacts] reads the one rule's target only where the check has
    // one rule; several rules are captioned as a count of them.
    final rule = check.rules.first;
    return [
      ...templates,
      ..._periodTemplates(
        rule,
        digits,
        running: running,
        today: today,
        pick: pick,
        line: line,
        facts:
            (
              state, {
              required value,
              required end,
              running = false,
              needed,
              lastDay = false,
            }) => _periodFacts(
              state,
              check,
              running: running,
              value: value,
              target: rule.target,
              satisfied: check.rules.length,
              end: end,
              lastDay: lastDay,
              needed: needed,
            ),
      ),
    ];
  }

  /// The captions one period's facts can take, from the code path that
  /// writes them ([facts]): every closed state, and while [running] every
  /// running one — the figures that vary in 8s at [digits] (the target's)
  /// and one more, by the locale's widest weekday or date or today. [rule]
  /// picks whether the 8s carry decimals. [line] dresses each — the check
  /// row's paused prefix and streak — so a check row and a rule row are
  /// sized over one sentence.
  List<String> _periodTemplates(
    CheckRule rule,
    int digits, {
    required bool running,
    required DateTime today,
    required DateTime Function(List<DateTime>, DateFormat) pick,
    required String Function(List<String> facts, {bool streak}) line,
    required List<String> Function(
      CheckRowState state, {
      required num value,
      required DateTime end,
      bool running,
      num? needed,
      bool lastDay,
    })
    facts,
  }) {
    final short = _figureEights(rule, digits);
    final long = _figureEights(rule, digits + 1);
    final ends = [
      _longestWeekdayEnd(today, pick),
      _longestDateEnd(today, pick),
    ];
    List<String> at(
      CheckRowState state, {
      bool running = false,
      num? value,
      num? needed,
      DateTime? end,
      bool lastDay = false,
    }) => facts(
      state,
      value: value ?? long,
      end: end ?? ends.first,
      running: running,
      needed: needed,
      lastDay: lastDay,
    );
    return [
      for (final state in const [
        CheckRowState.kept,
        CheckRowState.missed,
        CheckRowState.notCounted,
      ])
        line(at(state)),
      if (running) ...[
        line(at(CheckRowState.kept, running: true), streak: true),
        line(at(CheckRowState.missed, running: true), streak: true),
        line(at(CheckRowState.notCounted, running: true), streak: true),
        line(at(CheckRowState.behind, running: true), streak: true),
        // An at-least rule's "On course" counts up to the target, never
        // past it: the value at the target's width, with its decimals.
        line(
          at(
            CheckRowState.onCourse,
            running: true,
            value: rule.comparison == CheckComparison.atLeast ? short : long,
          ),
          streak: true,
        ),
        line(at(CheckRowState.open, running: true, needed: 0), streak: true),
        // The value and the amount at the target's width, and "one more",
        // which is wider than "8 more"; by the longest weekday, date, or
        // today.
        for (final lastDay in const [false, true])
          for (final end in ends)
            for (final needed in [short, 1])
              line(
                at(
                  CheckRowState.open,
                  running: true,
                  value: short,
                  needed: needed,
                  end: end,
                  lastDay: lastDay,
                ),
                streak: true,
              ),
      ],
    ];
  }

  /// A figure of [rule]'s in 8s, [width] digits whole, with the decimals a
  /// measure that is not counted can write.
  static num _figureEights(CheckRule rule, int width) =>
      _counted(rule) || rule.measure == CheckMeasure.minutes
      ? _eights(width)
      : _eights(width) +
            _eights(CheckMetrics.targetDecimals) /
                math.pow(10, CheckMetrics.targetDecimals);

  /// Whether a past timeframe's one period can still be running: a monthly
  /// or a yearly check's period holding the end of a shorter timeframe that
  /// has passed while that month or year runs on. A custom or one-time
  /// period has no calendar edge to test, so it may run on while today is
  /// within its most days of the timeframe's end.
  static bool _runsPast(
    PeriodShape period,
    CheckTimeframe timeframe,
    DateTime today,
  ) {
    final end = timeframe.end;
    if (!period.isCalendar) {
      return end.isBefore(today) &&
          CalendarCheckPeriods.dayCount(end, today) <= period.mostDays;
    }
    if (!CalendarCheckPeriods.isShorter(timeframe.scale.period, period)) {
      return false;
    }
    return switch (period) {
      TargetPeriod.month => end.year == today.year && end.month == today.month,
      TargetPeriod.year => end.year == today.year,
      _ => false,
    };
  }

  /// The most periods of [period] [timeframe] lists: what a strip's "Kept 3
  /// of 4 …" can count up to — a day check its days, a weekly one the
  /// strip's slots, a monthly one twelve, a custom length the slots its
  /// strip has, or as many as its shortest length fits in the scale plus
  /// one where it draws month shares.
  static int _mostPeriods(PeriodShape period, CheckTimeframe timeframe) {
    if (!period.isCalendar) {
      return CheckTimeframe.slotsOf(period, timeframe.scale) ??
          _fits(timeframe.scale.period.mostDays, period);
    }
    return switch (period) {
      TargetPeriod.day => CalendarCheckPeriods.dayCount(
        timeframe.start,
        timeframe.end,
      ),
      TargetPeriod.week =>
        CheckTimeframe.slotsOf(period, timeframe.scale) ??
            CheckMetrics.monthWeekSlots,
      _ => DateTime.monthsPerYear,
    };
  }

  /// The most periods of a repeating [shape] that share a span of [days]:
  /// as many of its shortest length as cover it, plus one for a period cut
  /// by its edges. A bound to size a figure by, at or above
  /// `CheckTimeframe.slotsOf`'s exact count (FQ) and never under it.
  static int _fits(int days, PeriodShape shape) =>
      (days + shape.leastDays - 1) ~/ shape.leastDays + 1;

  /// The day the locale names widest by [pick], as a week's end: seven days
  /// from the first of [today]'s year give every weekday.
  DateTime _longestWeekdayEnd(
    DateTime today,
    DateTime Function(List<DateTime>, DateFormat) pick,
  ) => pick([
    for (var i = 0; i < DateTime.daysPerWeek; i++)
      DateTime.utc(today.year, 1, 1 + i),
  ], _weekday);

  /// The month the locale's short date writes widest by [pick], on a
  /// two-digit day, as a month's or a year's end.
  DateTime _longestDateEnd(
    DateTime today,
    DateTime Function(List<DateTime>, DateFormat) pick,
  ) => pick([
    for (var m = 1; m <= DateTime.monthsPerYear; m++)
      DateTime.utc(today.year, m, _twoDigitDay),
  ], _dayMonth);

  /// A day of the month every month has, written in two digits.
  static const int _twoDigitDay = 28;

  String _longestCountsFrom(
    DateTime today,
    DateTime Function(List<DateTime>, DateFormat) pick,
  ) => l10n.calendarCheckCountsFromDay(
    _dayMonthYear.format(
      pick([
        for (var m = 1; m <= DateTime.monthsPerYear; m++)
          DateTime.utc(today.year, m, _twoDigitDay),
      ], _dayMonthYear),
    ),
  );

  /// "Ended Mar 14, 2027" at the locale's widest short date in [today]'s
  /// year by [pick].
  String _longestEndedOn(
    DateTime today,
    DateTime Function(List<DateTime>, DateFormat) pick,
  ) => _join([
    l10n.calendarCheckEndedOn(
      _dayMonthYear.format(pick(_twoDigitDays(today.year), _dayMonthYear)),
    ),
  ]);

  /// A two-digit day of every month of [year].
  static List<DateTime> _twoDigitDays(int year) => [
    for (var m = 1; m <= DateTime.monthsPerYear; m++)
      DateTime.utc(year, m, _twoDigitDay),
  ];

  static DateTime _longest(List<DateTime> days, DateFormat format) =>
      days.reduce(
        (a, b) => format.format(b).length > format.format(a).length ? b : a,
      );

  // ---------------------------------------------------------------------
  // N. A check's page (the pages spec §3).

  /// The first of [rule]'s categories the catalogue still holds, in the
  /// user's order — whose look its rule row wears; null for "Every
  /// category" and for a rule whose categories are all gone.
  String? firstCategoryId(CheckRule rule) {
    String? first;
    for (final id in rule.categoryIds) {
      final rank = _rank[id];
      if (rank == null) continue;
      if (first == null || rank < _rank[first]!) first = id;
    }
    return first;
  }

  /// The Now group's label, the running period's name: "Today", "This
  /// week", "This month", "This year"; a custom length "This period"; a
  /// one-time check "Now" while it runs and, once [ended], "Ended" — the
  /// look's K as the lead amended it, since "Now" would call a closed
  /// timeframe current.
  String runningPeriodName(PeriodShape period, {bool ended = false}) {
    if (period.isOnce) {
      return ended
          ? l10n.calendarCheckStateEnded
          : l10n.calendarCheckStartThisPeriod(period.selectName);
    }
    if (!period.isCalendar) return l10n.calendarCheckThisPeriod;
    return switch (period.unit) {
      TargetPeriod.day => l10n.calendarCheckToday,
      TargetPeriod.week => l10n.overviewPeriodThisWeek,
      TargetPeriod.month => l10n.overviewPeriodThisMonth,
      TargetPeriod.year => l10n.upcomingPeriodWholeYear,
    };
  }

  /// A rule row's caption: [result] over [period], one of a check judged
  /// per [kind] — the facts a one-rule check's row says ("3 of 5 · 2 more
  /// by Sunday"), said of this rule alone and count first, as the period
  /// row says them ("1 of 5 · Behind", "3 of 3 · done for the week", CC).
  /// [today] is date-only UTC.
  String ruleResultCaption(
    CheckRuleResult result,
    CheckPeriodResult period,
    PeriodShape kind, {
    required DateTime today,
  }) => _join(
    _ruleResultFacts(result, period, kind, today: today, spoken: false),
  );

  /// What a screen reader hears for a rule row (the pages spec §7.2):
  /// "{sentence}: {value} of {target}, {state}", the units said.
  String ruleResultSpoken(
    CheckRuleResult result,
    CheckPeriodResult period,
    PeriodShape kind, {
    required DateTime today,
  }) => l10n.reportDetailPeriodSpoken(
    sentence(result.rule),
    [
      ..._ruleResultFacts(result, period, kind, today: today, spoken: true),
      stateWord(checkRuleRowState(result, period)),
    ].join(ReportLabels.spokenSeparator),
  );

  List<String> _ruleResultFacts(
    CheckRuleResult result,
    CheckPeriodResult period,
    PeriodShape kind, {
    required DateTime today,
    required bool spoken,
  }) => _ruleFacts(
    checkRuleRowState(result, period),
    result.rule,
    kind,
    running: period.running,
    value: result.value,
    target: result.target,
    end: period.end,
    lastDay: period.end == today,
    spoken: spoken,
    word: !spoken,
    ruleRow: true,
  );

  /// Every caption [rule]'s row can take over one period of [kind], from
  /// the path [ruleResultCaption] takes — the running forms only while
  /// [running] — as [captionTemplates] sizes a check row; [widest] as
  /// there.
  List<String> ruleResultTemplates(
    CheckRule rule,
    PeriodShape kind, {
    required DateTime today,
    required bool running,
    DateTime Function(List<DateTime> days, DateFormat format)? widest,
  }) => _periodTemplates(
    rule,
    '${rule.target.abs().floor()}'.length,
    running: running,
    today: today,
    pick: widest ?? _longest,
    line: (facts, {streak = false}) => _join(facts),
    facts:
        (
          state, {
          required value,
          required end,
          running = false,
          needed,
          lastDay = false,
        }) => _ruleFacts(
          state,
          rule,
          kind,
          running: running,
          value: value,
          target: rule.target,
          end: end,
          lastDay: lastDay,
          needed: needed,
          ruleRow: true,
        ),
  );

  /// The Streak row's value: "4 weeks", "0 weeks" at none, and once the
  /// longest run is known and at least one, "4 weeks · best 11".
  String streakValue(int streak, int? best, PeriodShape period) {
    final run = l10n.calendarCheckPeriodCount(streak, period.selectName);
    if (best == null || best < 1) return _bind(run);
    return _join([run, l10n.calendarCheckStreakBest(best)]);
  }

  /// [streakValue]'s widest form, at the most periods a history holds, so
  /// the best part arriving moves nothing.
  List<String> streakTemplates(PeriodShape period) {
    final most = _eights('${_mostInHistory(period)}'.length);
    return [streakValue(most, most, period)];
  }

  /// The Kept row's value: "31 of 40 weeks · 78 %"; with nothing decided
  /// yet the running period's words ("This week open") while [open] — the
  /// running period is open and the check judged — else "Not counted", as
  /// the heading above says; blank while the figures are not read — never
  /// a dash or a zero that reads as one. The share says 100 % only when
  /// every decided period was kept and 0 % only when none was: "199 of 200
  /// days · 100 %" would read as none missed.
  String keptValue({
    required int? kept,
    required int? decided,
    required double? share,
    required PeriodShape period,
    required bool open,
  }) {
    if (kept == null || decided == null) return '';
    if (decided == 0 || share == null) {
      return open
          ? _upperFirst(l10n.calendarCheckOpenTail(period.selectName))
          : stateWord(CheckRowState.notCounted);
    }
    final percent = kept == decided
        ? CheckMetrics.percent
        : kept == 0
        ? 0
        : (share * CheckMetrics.percent).round().clamp(
            1,
            CheckMetrics.percent - 1,
          );
    return _join([
      l10n.calendarCheckKeptOfPeriods(kept, decided, period.selectName),
      l10n.reportPercent('$percent'),
    ]);
  }

  /// [keptValue]'s forms at the most periods a history holds.
  List<String> keptTemplates(PeriodShape period) {
    final most = _eights('${_mostInHistory(period)}'.length);
    return [
      keptValue(
        kept: most,
        decided: most,
        share: 1,
        period: period,
        open: false,
      ),
      for (final open in const [true, false])
        keptValue(kept: 0, decided: 0, share: null, period: period, open: open),
    ];
  }

  /// A check page's date: "March 3, 2026".
  String longDate(DateTime day) =>
      DateFormat.yMMMMd(l10n.localeName).format(day);

  /// [longDate]'s widest form in [today]'s year by [widest], on a
  /// two-digit day.
  List<String> longDateTemplates(
    DateTime today, {
    DateTime Function(List<DateTime> days, DateFormat format)? widest,
  }) {
    final format = DateFormat.yMMMMd(l10n.localeName);
    return [
      format.format(
        (widest ?? _longest)([
          for (var m = 1; m <= DateTime.monthsPerYear; m++)
            DateTime.utc(today.year, m, _twoDigitDay),
        ], format),
      ),
    ];
  }

  late final ReportLabels _report = ReportLabels(l10n);
  late final DateFormat _dayRow = DateFormat.MMMEd(l10n.localeName);
  late final DateFormat _monthName = DateFormat.MMMM(l10n.localeName);
  late final DateFormat _yearName = DateFormat.y(l10n.localeName);

  late final DateFormat _shortMonth = DateFormat.MMM(l10n.localeName);
  late final DateFormat _shortMonthYear = DateFormat.yMMM(l10n.localeName);

  /// A period's span by what it is (FC), the one formatter of every custom
  /// and one-time period: a single day, a calendar month and a calendar
  /// year as the shipped day, month and year read; whole months "Dec 2026 –
  /// Feb 2027", inside one year "Jan – Mar 2026"; whole years "2026 –
  /// 2027"; anything else its days, "Dec 7 – 20", the years by the week
  /// title's rule ([periodTitle]): bare when both ends are in [today]'s
  /// year, one other year named once ("Dec 7 – 20, 2025"), across New Year
  /// both ends dated.
  ///
  /// [row] is the form a period row takes under its year's section, as
  /// short as the shipped rows: a day "Mon, Dec 7", a month "December",
  /// whole months inside a year "Jan – Mar", days "Dec 7 – 20" and across
  /// New Year "Dec 28 – Jan 10" — bare, as the week row is. Whole months
  /// and years across a year's edge keep their years, and so does a span of
  /// days a year or longer, since such a period's rows stand under no year;
  /// [today] is not read.
  ///
  /// Every space inside a date is a no-break space, and so is the one
  /// before the dash (the look's H): a range breaks only after its dash.
  String range(
    DateTime start,
    DateTime end, {
    required DateTime today,
    bool row = false,
  }) {
    final first = DateTime.utc(start.year, start.month, start.day);
    final last = DateTime.utc(end.year, end.month, end.day);
    return _bindRange(_range(first, last, today: today, row: row));
  }

  String _range(
    DateTime first,
    DateTime last, {
    required DateTime today,
    required bool row,
  }) {
    if (first == last) {
      if (row) return _dayRow.format(first);
      return (first.year == today.year ? _dayTitle : _dayYearTitle).format(
        first,
      );
    }
    final sameYear = first.year == last.year;
    if (_wholeMonths(first, last)) {
      if (first.month == 1 && last.month == DateTime.monthsPerYear) {
        return sameYear
            ? _yearName.format(first)
            : l10n.reportYearSpan(
                _yearName.format(first),
                _yearName.format(last),
              );
      }
      if (sameYear && first.month == last.month) {
        return (row ? _monthName : _monthTitle).format(first);
      }
      if (!sameYear) {
        return l10n.reportYearSpan(
          _shortMonthYear.format(first),
          _shortMonthYear.format(last),
        );
      }
      return l10n.reportYearSpan(
        _shortMonth.format(first),
        (row ? _shortMonth : _shortMonthYear).format(last),
      );
    }
    final days = _report.weekSpan(first, last);
    final bare = row
        ? CalendarCheckPeriods.dayCount(first, last) <
              CheckMetrics.daysInLeapYear - 1
        : sameYear && first.year == today.year;
    if (bare) return days;
    if (sameYear) {
      return l10n.calendarCheckSpanOfYear(days, _yearName.format(first));
    }
    return l10n.reportYearSpan(
      _dayMonthYear.format(first),
      _dayMonthYear.format(last),
    );
  }

  /// Whether [first] through [last] are whole calendar months.
  static bool _wholeMonths(DateTime first, DateTime last) =>
      first.day == 1 &&
      DateTime.utc(last.year, last.month + 1, 0).day == last.day;

  /// [text] with every space bound but the one after its dash.
  static String _bindRange(String text) => text
      .replaceAll(' ', _noBreak)
      .replaceAll('$_noBreak–$_noBreak', '$_noBreak– ');

  /// What a screen reader hears for a custom or one-time period: a day and
  /// a whole month or year as [range] names them, else "from 7 December to
  /// 20 December", the years said where they differ — never the drawn dash.
  /// A chart's window is spoken by it too (`chartWindowSpoken`).
  String rangeSpoken(DateTime first, DateTime last) {
    if (first == last) return _dayTitle.format(first);
    if (_wholeMonths(first, last)) {
      final years = first.month == 1 && last.month == DateTime.monthsPerYear;
      if (first.year == last.year && (years || first.month == last.month)) {
        return (years ? _yearName : _monthTitle).format(first);
      }
      final name = years ? _yearName : _monthTitle;
      return l10n.reportYearSpanSpoken(name.format(first), name.format(last));
    }
    if (first.year == last.year) return _report.yearSpanSpoken(first, last);
    return l10n.reportYearSpanSpoken(longDate(first), longDate(last));
  }

  /// A period row's label (the pages spec §3.4): a day "Mon, Dec 7", a week
  /// "Dec 7 – 13", a month "December", a year "2026"; a custom or one-time
  /// period its [range] in the row form.
  String periodLabel(CheckPeriodResult period, PeriodShape kind) {
    if (!kind.isCalendar) {
      return range(period.start, period.end, today: period.start, row: true);
    }
    return switch (kind.unit) {
      TargetPeriod.day => _dayRow.format(period.start),
      TargetPeriod.week => _report.weekSpan(period.start, period.end),
      TargetPeriod.month => _monthName.format(period.start),
      TargetPeriod.year => _yearName.format(period.start),
    };
  }

  /// The spans a period of a custom or one-time [shape] can take around
  /// [year], to be written in their widest forms: a length of days or
  /// weeks from the 1st, a two-digit day and the 28th of every month — the
  /// last ones across a month's and December's across the year's edge —
  /// whole months from every month, whole years; a one-time timeframe of a
  /// month or longer also as whole months across a year's edge.
  static List<DateRange> _shapeSpans(PeriodShape shape, int year) {
    DateRange fromDay(int month, int day, int days) => (
      start: DateTime.utc(year, month, day),
      end: DateTime.utc(year, month, day + days - 1),
    );
    const starts = [1, 10, _twoDigitDay];
    final days = shape.onceDays;
    if (days != null) {
      return [
        for (var m = 1; m <= DateTime.monthsPerYear; m++) ...[
          for (final day in starts) fromDay(m, day, days),
          if (days >= _shortestMonth)
            (
              start: DateTime.utc(year, m),
              end: DateTime.utc(year + 1, m + 1, 0),
            ),
        ],
      ];
    }
    return switch (shape.unit) {
      TargetPeriod.day || TargetPeriod.week => [
        for (var m = 1; m <= DateTime.monthsPerYear; m++)
          for (final day in starts)
            fromDay(
              m,
              day,
              shape.every *
                  (shape.unit == TargetPeriod.week ? DateTime.daysPerWeek : 1),
            ),
      ],
      TargetPeriod.month => [
        for (var m = 1; m <= DateTime.monthsPerYear; m++)
          (
            start: DateTime.utc(year, m),
            end: DateTime.utc(year, m + shape.every, 0),
          ),
      ],
      TargetPeriod.year => [
        (
          start: DateTime.utc(year),
          end: DateTime.utc(year + shape.every - 1, DateTime.monthsPerYear, 31),
        ),
      ],
    };
  }

  /// February's days in a common year: a one-time timeframe this long can
  /// be a whole month.
  static const int _shortestMonth = 28;

  /// Every label a period row of [kind] can take around [today]'s year, for
  /// the caller to pick the widest by drawn width: each weekday in every
  /// month on a two-digit day, a week inside every month and one across its
  /// end — December's across the year — every month, a year; a custom or
  /// one-time period each span [_shapeSpans] gives, in the row form.
  List<String> periodLabelTemplates(PeriodShape kind, DateTime today) {
    final year = today.year;
    if (!kind.isCalendar) {
      return [
        for (final span in _shapeSpans(kind, year))
          range(span.start, span.end, today: today, row: true),
      ];
    }
    return switch (kind.unit) {
      TargetPeriod.day => [
        for (var m = 1; m <= DateTime.monthsPerYear; m++)
          for (var d = 0; d < DateTime.daysPerWeek; d++)
            _dayRow.format(DateTime.utc(year, m, _twoDigitDay - d)),
      ],
      TargetPeriod.week => [
        for (var m = 1; m <= DateTime.monthsPerYear; m++) ...[
          _report.weekSpan(
            DateTime.utc(year, m, _twoDigitDay - DateTime.daysPerWeek),
            DateTime.utc(year, m, _twoDigitDay - 1),
          ),
          _report.weekSpan(
            DateTime.utc(year, m, _twoDigitDay),
            DateTime.utc(year, m, _twoDigitDay + DateTime.daysPerWeek - 1),
          ),
        ],
      ],
      TargetPeriod.month => [
        for (var m = 1; m <= DateTime.monthsPerYear; m++)
          _monthName.format(DateTime.utc(year, m)),
      ],
      TargetPeriod.year => [_yearName.format(DateTime.utc(year))],
    };
  }

  /// A period row's caption (§3.4): "3 of 5 · Kept", "2 · limit 1 ·
  /// Missed", several rules "2 of 3 rules · Kept", left out "2 of 5 · Not
  /// counted", the running one "3 of 5 · Open" or its hint's word.
  String periodCaption(CheckPeriodResult period, CalendarCheck check) =>
      _join(_periodRowFacts(period, check, spoken: false));

  /// What a screen reader hears for a period row (§7.2): "{period}: {value}
  /// of {target}, {state}", the units said and the period in words, as the
  /// Report's period rows say theirs — "from 7 December to 13 December",
  /// "Monday, December 7" — never the drawn label's dash and short month.
  /// [kind] is what [period] was judged per where [check] has since moved
  /// to another period (a check's page between an edit and its read).
  String periodSpoken(
    CheckPeriodResult period,
    CalendarCheck check, {
    PeriodShape? kind,
  }) => l10n.reportDetailPeriodSpoken(
    switch (kind ?? check.shape) {
      final PeriodShape shape when !shape.isCalendar => rangeSpoken(
        period.start,
        period.end,
      ),
      TargetPeriod.day => _dayTitle.format(period.start),
      TargetPeriod.week => _report.yearSpanSpoken(period.start, period.end),
      final shape => periodLabel(period, shape),
    },
    _periodRowFacts(
      period,
      check,
      spoken: true,
    ).join(ReportLabels.spokenSeparator),
  );

  List<String> _periodRowFacts(
    CheckPeriodResult period,
    CalendarCheck check, {
    required bool spoken,
  }) {
    final word = stateWord(checkPeriodRowState(period));
    if (check.rules.length != 1 || period.rules.length != 1) {
      return [
        l10n.calendarCheckRulesOf(
          period.rules.where(_met).length,
          check.rules.length,
        ),
        word,
      ];
    }
    final result = period.rules.single;
    return [
      ..._progress(result.rule, result.value, result.target, spoken: spoken),
      word,
    ];
  }

  /// Every caption [check]'s period rows can take: each state's word after
  /// the progress, the value a digit wider than the target's in 8s, or the
  /// count of the rules.
  List<String> periodCaptionTemplates(CalendarCheck check) {
    const states = [
      CheckRowState.kept,
      CheckRowState.missed,
      CheckRowState.notCounted,
      CheckRowState.open,
      CheckRowState.onCourse,
      CheckRowState.behind,
    ];
    if (check.rules.length != 1) {
      final rules = l10n.calendarCheckRulesOf(
        check.rules.length,
        check.rules.length,
      );
      return [
        for (final state in states) _join([rules, stateWord(state)]),
      ];
    }
    final rule = check.rules.single;
    final value = _figureEights(
      rule,
      '${rule.target.abs().floor()}'.length + 1,
    );
    return [
      for (final state in states)
        _join([..._progress(rule, value, rule.target), stateWord(state)]),
    ];
  }

  /// A daily check's month label: "December".
  String monthName(int year, int month) =>
      _monthName.format(DateTime.utc(year, month));

  /// The year strip row's label (§3.4): "Kept 31 of 40 weeks", over the
  /// year's kept, missed and left-out periods; with none of them yet, the
  /// running period's words ("This week open").
  String yearStripLabel(CheckHistoryYear year, PeriodShape kind) {
    final total = year.kept + year.missed + year.excused;
    final period = kind.selectName;
    if (total == 0) return _upperFirst(l10n.calendarCheckOpenTail(period));
    return _bind(l10n.calendarCheckKeptOf(year.kept, total, period));
  }

  /// The year strip row's caption: "8 missed", then "1 not counted" when a
  /// period was left out — in the words its spoken twin says, which agree
  /// with the period in Romanian ("1 ratat" of a year, "1 ratată" of a
  /// week).
  String yearStripCaption(CheckHistoryYear year, PeriodShape kind) => _join([
    l10n.calendarCheckSpokenMissed(year.missed, kind.selectName),
    if (year.excused > 0)
      l10n.calendarCheckSpokenNotCounted(year.excused, kind.selectName),
  ]);

  /// [yearStripLabel]'s and [yearStripCaption]'s widest forms, at the most
  /// periods of [kind] a year holds.
  ({List<String> labels, List<String> captions}) yearStripTemplates(
    PeriodShape kind,
  ) {
    final most = _eights('${_mostInHistory(kind) ~/ _historySpan}'.length);
    final full = CheckHistoryYear(
      year: 0,
      periods: const [],
      kept: most,
      missed: most,
      excused: most,
    );
    return (
      labels: [
        _bind(l10n.calendarCheckKeptOf(most, most, kind.selectName)),
        _upperFirst(l10n.calendarCheckOpenTail(kind.selectName)),
      ],
      captions: [yearStripCaption(full, kind)],
    );
  }

  /// What a screen reader hears for the year strip row (§7.2): "2026: 31
  /// weeks kept, 8 missed, 1 not counted, this week open, 4 to come".
  String yearStripSpoken(
    String title,
    CheckHistoryYear year,
    PeriodShape kind, {
    required bool open,
    required int toCome,
  }) => l10n.reportDetailPeriodSpoken(
    title,
    [
      l10n.calendarCheckSpokenKept(year.kept, kind.selectName),
      if (year.missed > 0)
        l10n.calendarCheckSpokenMissed(year.missed, kind.selectName),
      if (year.excused > 0)
        l10n.calendarCheckSpokenNotCounted(year.excused, kind.selectName),
      if (open) l10n.calendarCheckOpenTail(kind.selectName),
      if (toCome > 0) l10n.calendarCheckSpokenToCome(toCome),
    ].join(ReportLabels.spokenSeparator),
  );

  /// The years a history spans, the running one included.
  static const int _historySpan = CheckMetrics.historyYears + 1;

  /// The most periods of [period] a check's history reads: what a streak
  /// or a share can count up to. A one-time check has its one period; a
  /// custom length as many per year as [_fits] bounds — at or above the
  /// slots a year's strip of it has (`CheckTimeframe.slotsOf(shape,
  /// CheckScale.year)`), and counted here too where the year draws month
  /// shares in its place.
  static int _mostInHistory(PeriodShape period) {
    if (period.isOnce) return 1;
    return _historySpan *
        (period.isCalendar
            ? switch (period.unit) {
                TargetPeriod.day => CheckMetrics.daysInLeapYear,
                TargetPeriod.week => CheckMetrics.yearWeekSlots,
                TargetPeriod.month => DateTime.monthsPerYear,
                TargetPeriod.year => 1,
              }
            : _fits(CheckMetrics.daysInLeapYear, period));
  }

  // ---------------------------------------------------------------------
  // O. A check's period sheet (the pages spec §4).

  late final DateFormat _dayTitle = DateFormat.MMMMEEEEd(l10n.localeName);
  late final DateFormat _dayYearTitle = DateFormat.yMMMMEEEEd(l10n.localeName);
  late final DateFormat _monthTitle = DateFormat.yMMMM(l10n.localeName);

  /// The period sheet's title: a day "Monday, December 7", a week "Dec 7 –
  /// 13", a month "December 2026", a year "2026" — the month and the year
  /// named in full, since the sheet stands alone over the page. A day
  /// outside [today]'s year names its year. A week is bare only when both
  /// its ends are in [today]'s year (EB); both in one other year, it names
  /// that year once, "Dec 7 – 13, 2025"; across New Year's Eve it dates both
  /// its ends, "Dec 29, 2025 – Jan 4, 2026", the running week included —
  /// whatever year it is listed under, since a bare "Dec 29 – Jan 4" reads
  /// as this year's only through its digits, and one year after it misdates
  /// one of its ends. A custom or one-time period is its [range].
  String periodTitle(
    CheckPeriodResult period,
    PeriodShape kind, {
    required DateTime today,
  }) {
    final start = period.start;
    if (!kind.isCalendar) return range(start, period.end, today: today);
    return switch (kind.unit) {
      TargetPeriod.day =>
        start.year == today.year
            ? _dayTitle.format(start)
            : _dayYearTitle.format(start),
      TargetPeriod.week =>
        start.year == today.year && period.end.year == today.year
            ? _report.weekSpan(start, period.end)
            : start.year == period.end.year
            ? l10n.calendarCheckSpanOfYear(
                _report.weekSpan(start, period.end),
                _yearName.format(start),
              )
            : _bind(
                l10n.reportYearSpan(
                  _dayMonthYear.format(start),
                  _dayMonthYear.format(period.end),
                ),
              ),
      TargetPeriod.month => _monthTitle.format(start),
      TargetPeriod.year => _yearName.format(start),
    };
  }

  /// An event's row on the period sheet: its day, then what it added to
  /// [rule] — "Mon, Dec 7 · +1", "· +35 min", "· +3 ticked", a number that
  /// is not summed bare ("· 35"); "· +1 missed" under the missed measure,
  /// "· missed" under any other, "· planned · +1", "· no number found". An
  /// occurrence that adds nothing — a day already counted — is its day
  /// alone.
  String sampleCaption(CheckRule rule, CheckEvidenceRow row) =>
      _join([_dayRow.format(row.day), ..._sampleFacts(rule, row)]);

  /// What a screen reader hears for an event's row (§7.2): "{title},
  /// {day}, added 1", "…, missed", "…, planned, added 1" — the units said.
  String sampleSpoken(CheckRule rule, CheckEvidenceRow row) => [
    row.title,
    _dayRow.format(row.day),
    ..._sampleFacts(rule, row, spoken: true),
  ].join(ReportLabels.spokenSeparator);

  /// Every caption [rule]'s event rows can take: the locale's widest day,
  /// alone and with each form of [sampleCaption] the rule can show, the
  /// figures in 8s — so a row's height follows the rule, never its value.
  List<String> sampleCaptionTemplates(
    CheckRule rule,
    DateTime today, {
    DateTime Function(List<DateTime> days, DateFormat format)? widest,
  }) {
    final day = _dayRow.format(
      (widest ?? _longest)([
        for (var m = 1; m <= DateTime.monthsPerYear; m++)
          for (var d = 0; d < DateTime.daysPerWeek; d++)
            DateTime.utc(today.year, m, _twoDigitDay - d),
      ], _dayRow),
    );
    final amount = _sampleAmount(rule, _sampleEights(rule), spoken: false);
    final missedMeasure = rule.measure == CheckMeasure.missed;
    return [
      day,
      _join([
        day,
        missedMeasure
            ? l10n.calendarCheckSampleAddedMissed
            : l10n.calendarCheckSampleMissed,
      ]),
      _join([day, l10n.calendarCheckSamplePlanned]),
      if (!missedMeasure) ...[
        _join([day, amount]),
        _join([day, l10n.calendarCheckSamplePlanned, amount]),
      ],
      if (rule.measure == CheckMeasure.number)
        _join([day, l10n.calendarCheckSampleNoNumber]),
    ];
  }

  /// The most whole digits one occurrence adds where it is not 1: a day's
  /// minutes (1440), its hours (24), a description's ticked boxes.
  static const int _sampleMinutesDigits = 4;
  static const int _sampleHoursDigits = 2;
  static const int _sampleTasksDigits = 2;

  num _sampleEights(CheckRule rule) => switch (rule.measure) {
    CheckMeasure.minutes => _eights(_sampleMinutesDigits),
    CheckMeasure.hours => _figureEights(rule, _sampleHoursDigits),
    CheckMeasure.tasks => _eights(_sampleTasksDigits),
    CheckMeasure.number => _figureEights(
      rule,
      '${rule.target.abs().floor()}'.length + 1,
    ),
    _ => _eights(1),
  };

  List<String> _sampleFacts(
    CheckRule rule,
    CheckEvidenceRow row, {
    bool spoken = false,
  }) {
    if (row.noValue) return [l10n.calendarCheckSampleNoNumber];
    final added = row.added;
    if (row.missed) {
      if (rule.measure != CheckMeasure.missed || added == null) {
        return [l10n.calendarCheckSampleMissed];
      }
      return spoken
          ? [
              l10n.calendarCheckSampleMissed,
              _sampleAmount(rule, added, spoken: true),
            ]
          : [l10n.calendarCheckSampleAddedMissed];
    }
    // A found 0 is a fact of the text; any other 0 is an occurrence that
    // adds nothing, as a day already counted.
    final adds =
        added != null && (added != 0 || rule.measure == CheckMeasure.number);
    return [
      if (row.planned) l10n.calendarCheckSamplePlanned,
      if (adds) _sampleAmount(rule, added, spoken: spoken),
    ];
  }

  /// One occurrence's [added] in [rule]'s words: "+1", "+35 min", "+1.5 h",
  /// "+3 ticked", "+35"; spoken "added 35 minutes". A number the rule does
  /// not sum stands bare, since the rows are not to be added up.
  String _sampleAmount(CheckRule rule, num added, {required bool spoken}) {
    final value = switch (rule.measure) {
      CheckMeasure.minutes =>
        spoken ? l10n.reportMinutesSpoken(_int(added)) : figure(rule, added),
      CheckMeasure.hours => spoken ? _hoursSpoken(added) : figure(rule, added),
      CheckMeasure.tasks => l10n.calendarCheckSampleTicked(_int(added)),
      // Never [figure], which rounds a "times" use's value to a count.
      CheckMeasure.number => _decimal.format(added),
      _ => _count.format(_int(added)),
    };
    final summed =
        rule.measure != CheckMeasure.number ||
        rule.number?.use == CheckNumberUse.total;
    if (!summed) return value;
    return spoken
        ? l10n.calendarCheckSampleSpokenAdded(value)
        : l10n.calendarCheckSampleAdded(value);
  }

  /// [hours] with the unit spelled out, the figure the caption draws: "1.5
  /// hours", a whole "1 hour".
  String _hoursSpoken(num hours) {
    final drawn = _decimal.format(hours);
    final whole = int.tryParse(
      drawn.replaceAll(_decimal.symbols.GROUP_SEP, ''),
    );
    return whole != null
        ? l10n.reportWholeHoursSpoken(whole)
        : l10n.reportHoursSpoken(drawn);
  }

  // ---------------------------------------------------------------------
  // K. The band's count line.

  /// The band's count line: "3 kept · 1 missed · 5 open", a figure at 0
  /// dropped ("3 kept · 2 open"); with nothing to count, a no-break space,
  /// so the line keeps its height.
  String countLine({
    required int kept,
    required int missed,
    required int open,
  }) {
    final parts = [
      if (kept > 0) l10n.calendarCheckSummaryKept(kept),
      if (missed > 0) l10n.calendarCheckSummaryMissed(missed),
      if (open > 0) l10n.calendarCheckSummaryOpen(open),
    ];
    return parts.isEmpty ? _noBreak : _join(parts);
  }

  /// [countLine] over [summaries], each counted by its tally: "3 kept · 2
  /// open".
  String countLineOf(Iterable<CheckSummary> summaries) {
    var kept = 0, missed = 0, open = 0;
    for (final summary in summaries) {
      switch (summary.tally) {
        case CheckTally.kept:
          kept++;
        case CheckTally.missed:
          missed++;
        case CheckTally.open:
          open++;
        case null:
          break;
      }
    }
    return countLine(kept: kept, missed: missed, open: open);
  }

  // ---------------------------------------------------------------------
  // O. A check's notification (record §4.11).

  /// What a notification says of [period] of [check], as of [today]: the
  /// sentence the check's row says of the one period it shows, through the
  /// row's own path — "Kept · 5 of 5 · 4 in a row", "Missed · 3 of 5",
  /// "Kept · 2 of 2 rules", "3 of 5 · 2 more by Sunday" — so a notification
  /// never words a period otherwise than the Checks page. [streak] is the
  /// row's run, said from two periods on as the row says it; 0 says none.
  ///
  /// One rule behind adds what is left and by when, as the open form says
  /// it ("Behind · 1 of 5 · 4 more by Sunday"): the row has its meter beside
  /// it, a notification has nothing else to show how far off the pace is.
  String noticeText(
    CheckPeriodResult period,
    CalendarCheck check, {
    required DateTime today,
    int streak = 0,
  }) {
    final result = period.rules.isEmpty ? null : period.rules.first;
    final state = checkPeriodRowState(period);
    final left = result == null ? 0 : result.target - (result.value ?? 0);
    return _join([
      ..._periodFacts(
        state,
        check,
        running: period.running,
        value: result?.value,
        target: result?.target ?? 0,
        planned: result == null ? null : _plannedUpToTarget(result),
        satisfied: period.rules.where(_met).length,
        end: period.end,
        lastDay: period.end == today,
      ),
      if (state == CheckRowState.behind &&
          check.rules.length == 1 &&
          result != null &&
          result.rule.comparison == CheckComparison.atLeast &&
          CalendarCheckEvaluator.addsUp(result.rule) &&
          left > CheckRuleResult.tolerance)
        _more(
          result.rule,
          check.shape,
          left,
          period.end,
          lastDay: period.end == today,
        ),
      if (streak >= _streakFrom) _streak(streak),
    ]);
  }

  /// One rule's line under a notification of a check with several rules:
  /// the rule's sentence, then its row's caption over [period] — what the
  /// period sheet's rule row says, on one line ("Cardio · at least 5 times ·
  /// 5 of 5 · Kept").
  String noticeRuleLine(
    CheckRuleResult result,
    CheckPeriodResult period,
    PeriodShape kind, {
    required DateTime today,
  }) => _join([
    sentence(result.rule),
    ruleResultCaption(result, period, kind, today: today),
  ]);

  // ---------------------------------------------------------------------
  // P. A check's notices: the editor's two rows and the notice sheet's
  // read-back (sheets §5.2, §5.4). Times come in formatted: the clock's
  // format is the device's, which only a widget can read.

  /// 1 January 2024 was a Monday: a `DateTime` weekday names its day from
  /// here.
  static final DateTime _aMonday = DateTime.utc(2024);

  String _weekdayName(int weekday) =>
      _weekday.format(DateTime.utc(_aMonday.year, _aMonday.month, weekday));

  /// The last weekday of a week that starts on [weekStart].
  static int _weekLastDay(int weekStart) =>
      (weekStart + DateTime.daysPerWeek - 2) % DateTime.daysPerWeek + 1;

  /// The weekday a weekly result fires on: the week's last day, or the next
  /// week's first.
  static int _resultWeekday(CheckNotice result, int weekStart) =>
      _resultOffset(result) == 0 ? _weekLastDay(weekStart) : weekStart;

  /// The weekday a weekly reminder fires on, so many days before the end.
  static int _reminderWeekday(CheckNotice reminder, int weekStart) =>
      (_weekLastDay(weekStart) -
              1 -
              _reminderOffset(reminder, TargetPeriod.week)) %
          DateTime.daysPerWeek +
      1;

  /// Read clamped as the planner reads them.
  static int _resultOffset(CheckNotice result) =>
      result.offset.clamp(0, CheckNotice.maxResultOffset);

  static int _reminderOffset(CheckNotice reminder, PeriodShape period) =>
      reminder.offset.clamp(0, CheckNotice.maxReminderOffset(period));

  /// The notice sheet's When item for a result [offset]: a daily check's
  /// last day is "The same day". A custom or one-time period reads as a
  /// month does (§11.3.6): its last day, never a weekday.
  String resultWhen(int offset, PeriodShape period) => offset == 0
      ? (period == TargetPeriod.day
            ? l10n.calendarCheckNoticeSameDay
            : l10n.calendarCheckNoticeLastDay)
      : l10n.calendarCheckNoticeDayAfter;

  /// The editor's Result row's value (sheets §5.4, X): "Off", or the day it
  /// fires and [time] — "Sunday · 20:00", "The day after · 08:00". A week's
  /// day is named as a value stands alone, its first letter raised.
  String resultValue(
    CheckNotice result,
    PeriodShape period, {
    required int weekStart,
    required String time,
  }) {
    if (!result.on) return l10n.calendarCheckNoticeOff;
    final when = period == TargetPeriod.week
        ? _upperFirst(_weekdayName(_resultWeekday(result, weekStart)))
        : resultWhen(_resultOffset(result), period);
    return _join([when, time]);
  }

  /// The editor's Reminder row's value: "Off"; on with no "at least" rule,
  /// the reason it arms nothing (§5.3); else "Friday · 18:00", "The last
  /// day · 18:00", "2 days before · 18:00".
  String reminderValue(
    CheckNotice reminder,
    PeriodShape period, {
    required int weekStart,
    required String time,
    required bool canRemind,
  }) {
    if (!reminder.on) return l10n.calendarCheckNoticeOff;
    if (!canRemind) return l10n.calendarCheckReminderUnavailable;
    final offset = _reminderOffset(reminder, period);
    final when = switch (period) {
      TargetPeriod.day => l10n.calendarCheckNoticeSameDay,
      TargetPeriod.week => _upperFirst(
        _weekdayName(_reminderWeekday(reminder, weekStart)),
      ),
      _ =>
        offset == 0
            ? l10n.calendarCheckNoticeLastDay
            : l10n.calendarCheckNoticeDaysBefore(offset),
    };
    return _join([when, time]);
  }

  String _resultSentence(
    CheckNotice result,
    PeriodShape period,
    int weekStart,
    String time,
  ) {
    final dayAfter = _resultOffset(result) == 1;
    return switch (period) {
      TargetPeriod.day =>
        dayAfter
            ? l10n.calendarCheckReadResultDailyNext(time)
            : l10n.calendarCheckReadResultDaily(time),
      TargetPeriod.week => l10n.calendarCheckReadResultOn(
        _weekdayName(_resultWeekday(result, weekStart)),
        time,
      ),
      _ =>
        dayAfter
            ? l10n.calendarCheckReadResultDayAfter(time)
            : l10n.calendarCheckReadResultLastDay(time),
    };
  }

  String _reminderSentence(
    CheckNotice reminder,
    PeriodShape period,
    int weekStart,
    String time,
  ) {
    final offset = _reminderOffset(reminder, period);
    return switch (period) {
      TargetPeriod.day => l10n.calendarCheckReadReminderDaily(time),
      TargetPeriod.week => l10n.calendarCheckReadReminderOn(
        _weekdayName(_reminderWeekday(reminder, weekStart)),
        time,
      ),
      _ =>
        offset == 0
            ? l10n.calendarCheckReadReminderLastDay(time)
            : l10n.calendarCheckReadReminderBefore(offset, time),
    };
  }

  /// The notice sheet's read-back (sheets §5.2): what will be sent, in
  /// sentences. [paused] says nothing is sent, in place of every other
  /// sentence (ED): what is set would read as a promise a paused check does
  /// not keep. [held] — ten others notify and this check came in silent —
  /// says why its switches cannot be turned on (DX); [waits] says ten others
  /// before it take the places, only while it would count (EC) — a result
  /// on, or a reminder on with an "at least" rule. A reminder that cannot
  /// be sent has no sentence: with no "at least" rule it arms nothing
  /// (§5.3), and at its result's instant the plan leaves it out (DW), which
  /// is said in its place (DY). [ended] — the check's last day has passed —
  /// says only that nothing is sent because it has ended, before even
  /// [paused] (§11.3.6, ED's twin): an ended check sends nothing whatever
  /// else it is.
  String noticeReadBack({
    required CheckNotice result,
    required CheckNotice reminder,
    required PeriodShape period,
    required int weekStart,
    required bool canRemind,
    required bool paused,
    required bool held,
    required bool waits,
    required String resultTime,
    required String reminderTime,
    bool ended = false,
  }) {
    if (ended) return l10n.calendarCheckReadEnded;
    if (paused) return l10n.calendarCheckReadPaused;
    if (held) return l10n.calendarCheckReadTenFull(CheckMetrics.maxNotifying);
    if (waits && (result.on || (reminder.on && canRemind))) {
      return l10n.calendarCheckReadTen(CheckMetrics.maxNotifying);
    }
    final sentences = [
      if (result.on) _resultSentence(result, period, weekStart, resultTime),
      if (reminder.on && canRemind)
        _shadowed(result, reminder, period)
            ? l10n.calendarCheckReadReminderShadowed
            : _reminderSentence(reminder, period, weekStart, reminderTime),
    ];
    return sentences.isEmpty
        ? l10n.calendarCheckReadNothing
        : sentences.map(_bind).join(' ');
  }

  /// The planner's own answer, so the read-back never promises a reminder
  /// the plan leaves out (DY).
  static bool _shadowed(
    CheckNotice result,
    CheckNotice reminder,
    PeriodShape period,
  ) => CalendarCheckNoticePlanner.reminderShadowed(
    result: result,
    reminder: reminder,
    period: period,
  );

  /// Every read-back the notice sheet can show, for its slot: each
  /// period's sentences at the locale's longest weekday and [time] — the
  /// widest clock, 23:59 as the device writes it — every count form of the
  /// days before, and the lines that stand alone. Every period's, so a
  /// sheet is one height whatever its check counts by: the four units', a
  /// custom length's at the reminder's ceiling and a one-time timeframe's.
  List<String> noticeReadBackTemplates({required String time}) {
    var widestDay = DateTime.monday;
    for (var day = DateTime.monday; day <= DateTime.sunday; day++) {
      if (_weekdayName(day).length > _weekdayName(widestDay).length) {
        widestDay = day;
      }
    }
    // A weekly notice's day is named from its week start and offset: these
    // land the result's and the reminder's on the widest day.
    final resultWeekStart = widestDay % DateTime.daysPerWeek + 1;
    final templates = <String>{
      l10n.calendarCheckReadNothing,
      l10n.calendarCheckReadPaused,
      l10n.calendarCheckReadTen(CheckMetrics.maxNotifying),
      l10n.calendarCheckReadTenFull(CheckMetrics.maxNotifying),
      l10n.calendarCheckReadEnded,
    };
    for (final period in <PeriodShape>[
      ...TargetPeriod.values,
      const CheckShape(unit: TargetPeriod.month, every: 2),
      const CheckShape(
        unit: TargetPeriod.day,
        onceDays: CheckMetrics.onceMaxDays,
      ),
    ]) {
      final most = CheckNotice.maxReminderOffset(period);
      final reminders = [
        for (final offset in {0, 1, CheckMetrics.reminderManyDays, most})
          if (offset <= most)
            _reminderSentence(
              CheckNotice(on: true, offset: offset),
              period,
              resultWeekStart,
              time,
            ),
        l10n.calendarCheckReadReminderShadowed,
      ];
      for (final offset in [0, CheckNotice.maxResultOffset]) {
        final result = _resultSentence(
          CheckNotice(on: true, offset: offset),
          period,
          offset == 0 ? resultWeekStart : widestDay,
          time,
        );
        templates.add(_bind(result));
        for (final reminder in reminders) {
          templates.add('${_bind(result)} ${_bind(reminder)}');
        }
      }
      templates.addAll(reminders.map(_bind));
    }
    return templates.toList();
  }

  // ---------------------------------------------------------------------
  // Q. A check's period: the editor's Period group and the length sheet
  // (§11.3.7, the look's §2 and §3).

  /// The editor's Repeats value, a whole phrase (FD): "Every week", "Every
  /// 2 weeks", "Doesn't repeat".
  String repeatsValue(PeriodShape shape) => shape.isOnce
      ? l10n.calendarCheckRepeatOnce
      : repeatEvery(shape.every, shape.unit);

  /// "Every 2 weeks" for [count] [unit]s; a count of one is the unit's own
  /// phrase, "Every week", as the Checks page's group names it. Bound from
  /// the figure on ([_bindFromFigure]): the phrase may break before it,
  /// never inside a word.
  String repeatEvery(int count, TargetPeriod unit) => count == 1
      ? periodGroup(unit)
      : _bindFromFigure(l10n.calendarCheckRepeatEvery(count, unit.name));

  /// Every value the Repeats row can show: the four units' phrases, each
  /// unit at its ceiling ("Every 999 days", `CheckMetrics.everyMaxOf`) and
  /// "Doesn't repeat".
  List<String> repeatsTemplates() => [
    for (final unit in TargetPeriod.values) periodGroup(unit),
    for (final unit in TargetPeriod.values)
      repeatEvery(CheckMetrics.everyMaxOf(unit), unit),
    l10n.calendarCheckRepeatOnce,
  ];

  /// The length sheet's Unit value, the unit's plural word: "Days",
  /// "Weeks", "Months", "Years" — the words a check's page heads its lists
  /// with.
  String unitWord(TargetPeriod unit) => switch (unit) {
    TargetPeriod.day => l10n.reportDetailDays,
    TargetPeriod.week => l10n.reportDetailWeeks,
    TargetPeriod.month => l10n.reportDetailMonths,
    TargetPeriod.year => l10n.calendarCheckYears,
  };

  /// What holds the length sheet's Done above [unit]'s ceiling (the look's
  /// D): "At most 99 weeks.", bound from the figure on as [repeatEvery] is.
  String lengthMax(int count, TargetPeriod unit) =>
      _held(_bindFromFigure(l10n.calendarCheckLengthMax(count, unit.name)));

  /// What holds the length sheet's Done while the field holds no number:
  /// "Enter a number.".
  String get lengthEmpty => _held(l10n.calendarCheckTargetEmpty);

  /// What holds Save, or the length sheet's Done, while a one-time
  /// timeframe reaches past its bound: "At most 10 years.".
  String get tooLong =>
      _held(l10n.calendarCheckOnceTooLong(CheckMetrics.untilMaxYears));

  /// What holds the length sheet's Done while a duration's last day falls
  /// after [bound], the Until date picker's own (FW): "No later than Dec
  /// 11, 2036.". The day, not a count of years: a duration of 10 years from
  /// a day ahead is 10 years, and "At most 10 years." would call it more.
  String untilTooLate(DateTime bound) =>
      _held(l10n.calendarCheckUntilTooLate(_tightDate(bound)));

  /// What holds Save while the last day is before the start: "The end is
  /// before the start.".
  String get endBeforeStart => _held(l10n.calendarCheckEndBeforeStart);

  /// A held reason as the read-back slot stands it, among sentences that
  /// each end in a full stop. Here, not in the catalogue: a rule's caption
  /// says "Enter a number" without one.
  static String _held(String reason) => _oneStop('$reason.');

  /// The editor's Until value: "No end", or the last day, "Mar 14, 2027".
  String untilValue(DateTime? endDay) => endDay == null
      ? l10n.calendarCheckUntilNone
      : _dayMonthYear.format(endDay);

  /// Every value the Until row can show: "No end" and the locale's widest
  /// short date in [today]'s year by [widest], on a two-digit day.
  List<String> untilTemplates(
    DateTime today, {
    DateTime Function(List<DateTime> days, DateFormat format)? widest,
  }) => [
    l10n.calendarCheckUntilNone,
    _dayMonthYear.format(
      (widest ?? _longest)(_twoDigitDays(today.year), _dayMonthYear),
    ),
  ];

  /// The Counts from menu's middle item for [shape] (the look's §2): the
  /// shipped word for a calendar unit ("This week"), "Now" for a custom
  /// length, "Today" for a one-time check, whose timeframe starts on a day.
  String startCreatedWord(PeriodShape shape) =>
      l10n.calendarCheckStartThisPeriod(
        shape.isOnce ? TargetPeriod.day.name : shape.selectName,
      );

  /// A one-time check's Length value (the look's M): "90 days", "3,660
  /// days" — its digits grouped as the editor's read-back groups them.
  String lengthValue(int days) => l10n.calendarCheckLengthDays(days);

  /// [day] as a short date that never wraps inside itself.
  String _tightDate(DateTime day) =>
      _dayMonthYear.format(day).replaceAll(' ', _noBreak);

  /// The editor's Period read-back for [draft] (§11.3.7 item 4) and whether
  /// it holds Save: a calendar repeat "Each week is kept or missed on its
  /// own."; a custom length "This period: Dec 7 – 20." or, before a date
  /// start, "The first period: Jan 4 – 17, 2027."; either with an end adds
  /// "The last one ends on Mar 14, 2027." — the last day of the period
  /// holding it, its pronoun agreeing with the period's name; once [today]
  /// is past that day, "Each week is kept or missed on its own. Ended Dec
  /// 20, 2026." whatever the length; a one-time check "90 days, judged as
  /// a whole.". Held (the
  /// look's G), and in this order: a last day before the start, "The end
  /// is before the start."; a timeframe past `CheckMetrics.onceMaxDays`,
  /// "At most 10 years.". A days rule above the shape is its rule row's to
  /// say. [today] is date-only UTC; [weekStart] places a week.
  ///
  /// The start is a date start's day, or — given [madeOn], the local day
  /// the check was made — for a start "when it was made" the first day of
  /// the period holding [madeOn]: a last day before it leaves the check no
  /// period at all (FH). A first-event start is never held, since an
  /// earlier event can still give it a period (FK); a last day that is
  /// merely past is allowed, and read as "Ended …".
  ({String text, bool held}) periodReadBack(
    CalendarCheck draft, {
    required DateTime today,
    required int weekStart,
    DateTime? madeOn,
  }) {
    final first = draft.once || draft.start == CheckStart.date
        ? draft.startDay
        : draft.start == CheckStart.created && madeOn != null
        ? CalendarCheckPeriods.of(draft, weekStart: weekStart).startOf(madeOn)
        : null;
    final endDay = draft.endDay;
    if (endDay != null && first != null && endDay.isBefore(first)) {
      return (text: endBeforeStart, held: true);
    }
    final shape = draft.shape;
    final once = shape.onceDays;
    if (once != null) {
      if (once > CheckMetrics.onceMaxDays) {
        return (text: tooLong, held: true);
      }
      return (text: l10n.calendarCheckReadOnce(once), held: false);
    }
    final periods = CalendarCheckPeriods.of(draft, weekStart: weekStart);
    final last = periods.lastPeriodOf(draft);
    if (last != null && today.isAfter(periods.endOf(last))) {
      // No period runs any more: naming one would speak of a period that
      // does not exist.
      return (
        text:
            '${l10n.calendarCheckReadEach(shape.selectName)} '
            '${_endedReadBack(periods.endOf(last))}',
        held: false,
      );
    }
    final String lead;
    if (shape.isCalendar) {
      lead = l10n.calendarCheckReadEach(shape.unit.name);
    } else {
      final start = periods.startOf(
        first != null && first.isAfter(today) ? first : today,
      );
      lead = periodSpanReadBack(start, periods.endOf(start), today: today);
    }
    if (last == null) return (text: lead, held: false);
    final lastEnds = l10n.calendarCheckReadLastEnds(
      shape.selectName,
      _tightDate(periods.endOf(last)),
    );
    return (text: '$lead $lastEnds', held: false);
  }

  /// The read-back's second sentence once a draft's last period is over:
  /// "Ended Dec 20, 2026.".
  String _endedReadBack(DateTime until) =>
      _oneStop('${l10n.calendarCheckEndedOn(_tightDate(until))}.');

  /// Every text [periodReadBack] can show in one open of the editor,
  /// whatever Repeats is set to (the look's F): each unit's and a
  /// period's "Each … on its own.", alone, with its own last-ends sentence
  /// and with "Ended …";
  /// "This period" and "The first period" at the widest range across a
  /// year's edge, alone and with it; "3,660 days, judged as a whole."; the
  /// two held texts. The dates are the locale's widest by [widest]; the
  /// ranges are every month's, for the caller to measure.
  List<String> periodReadBackTemplates(
    DateTime today, {
    DateTime Function(List<DateTime> days, DateFormat format)? widest,
  }) {
    final widestDay = (widest ?? _longest)(
      _twoDigitDays(today.year),
      _dayMonthYear,
    );
    final date = _tightDate(widestDay);
    final names = [...TargetPeriod.values.map((p) => p.name), 'other'];
    // Each lead with the last-ends sentence of the period it names: a
    // custom length's spans name `other`.
    final leads = [
      for (final name in names) (l10n.calendarCheckReadEach(name), name),
      for (final span in _widestSpanReadBacks(today)) (span, 'other'),
    ];
    return [
      for (final (lead, name) in leads) ...[
        lead,
        '$lead ${l10n.calendarCheckReadLastEnds(name, date)}',
      ],
      for (final name in names)
        '${l10n.calendarCheckReadEach(name)} ${_endedReadBack(widestDay)}',
      l10n.calendarCheckReadOnce(CheckMetrics.onceMaxDays),
      endBeforeStart,
      tooLong,
    ];
  }

  /// The read-back of a custom length's period from [start] through [end]:
  /// "This period: Dec 7 – 20." while it holds [today] or is past, "The
  /// first period: Jan 4 – 17, 2027." while it is ahead — the editor's and
  /// the length sheet's Every form alike.
  String periodSpanReadBack(
    DateTime start,
    DateTime end, {
    required DateTime today,
  }) {
    final span = range(start, end, today: today);
    return _oneStop(
      start.isAfter(today)
          ? l10n.calendarCheckReadFirstPeriod(span)
          : l10n.calendarCheckReadThisPeriod(span),
    );
  }

  /// [sentence] with one full stop where a range's abbreviated month
  /// already ends it ("… 13. Dez."), as German and Romanian write it.
  static String _oneStop(String sentence) => sentence.endsWith('..')
      ? sentence.substring(0, sentence.length - 1)
      : sentence;

  /// The length sheet's read-back in its Lasts form: the day the duration
  /// fills (EX), "Until Mar 14, 2027.".
  String untilDayReadBack(DateTime day) =>
      l10n.calendarCheckReadUntilDay(_tightDate(day));

  /// Every read-back the length sheet can show in one of its forms — the
  /// one it opened in and keeps ([lasts]), so its slot is not held at the
  /// other form's longest sentence: in the Every form "This period" and
  /// "The first period" at every month's range across a year's edge, in
  /// the Lasts form "Until …" and "No later than …" at the locale's widest
  /// date by [widest] and a duration too long; in both what else holds
  /// Done — an empty number, each unit's ceiling ("At most 99 weeks.").
  List<String> lengthReadBackTemplates(
    DateTime today, {
    required bool lasts,
    DateTime Function(List<DateTime> days, DateFormat format)? widest,
  }) => [
    if (lasts) ...[
      for (final sentence in [untilDayReadBack, untilTooLate])
        sentence(
          (widest ?? _longest)(_twoDigitDays(today.year), _dayMonthYear),
        ),
      tooLong,
    ] else
      ..._widestSpanReadBacks(today),
    lengthEmpty,
    for (final unit in TargetPeriod.values)
      lengthMax(CheckMetrics.everyMaxOf(unit), unit),
  ];

  /// [periodSpanReadBack]'s two sentences over a range across a year's edge
  /// from each month's two-digit day, both its ends dated — the widest
  /// form [range] writes — for the caller to measure.
  List<String> _widestSpanReadBacks(DateTime today) => [
    for (final day in _twoDigitDays(today.year))
      for (final sentence in [
        l10n.calendarCheckReadThisPeriod,
        l10n.calendarCheckReadFirstPeriod,
      ])
        _oneStop(
          sentence(
            range(
              day,
              DateTime.utc(day.year + 1, day.month, day.day),
              today: today,
            ),
          ),
        ),
  ];
}
