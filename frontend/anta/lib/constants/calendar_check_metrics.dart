import 'saved_list_name.dart';

/// The data limits of calendar checks (`docs/calendar-checks-roadmap.md`
/// §4.14): what the store, the codec, the reader of a number in the text and
/// the notice planner bound. Geometry lives with the surfaces, never here.
abstract final class CheckMetrics {
  /// Checks a database may hold; `CalendarCheckService.create` refuses past
  /// it, a restore does not (Y).
  static const int maxChecks = 50;

  /// Rules in one check (F); a payload with more decodes unreadable.
  static const int maxRules = 4;

  /// Checks that may notify at once, the first by order (U).
  static const int maxNotifying = 10;

  /// Fire instants armed ahead per notice (§4.11).
  static const int noticeFiresAhead = 2;

  /// A check's name, as long as a saved list's.
  static const int nameMaxLength = kSavedListNameMaxLength;

  /// The label a number is read by ("minutes").
  static const int labelMaxLength = 40;

  /// A custom pattern's length (K).
  static const int patternMaxLength = 200;

  /// The largest count a custom pattern's repeat may name (`{n}`,
  /// `{n,m}`): the matcher compiles a counted repeat as that many copies,
  /// so a count is size. A hundred covers any honest "up to so many digits".
  static const int patternMaxCount = 100;

  /// Instructions a compiled custom pattern may hold. A text's scan costs
  /// at most its length times this; the longest honest pattern compiles to
  /// a few hundred, and two thousand still leaves the step budget, not this,
  /// as what ends a hostile one.
  static const int patternMaxProgram = 2000;

  /// Matcher steps one text's scan may take before it stops with no value:
  /// a count, never a clock, so the verdict is the same on every device.
  /// On a full 2,000-character text a pattern like `(\d+)\s*min` takes some
  /// thirty thousand steps and a repeat of words like `(\w+\s?){12}x` under
  /// three hundred thousand; the worst program spends the whole budget in
  /// about twenty milliseconds on a desktop.
  static const int patternStepBudget = 1000000;

  /// A rule's "containing" filter.
  static const int containsMaxLength = 60;

  /// The characters of one text a number is read from (K).
  static const int scanMaxChars = 2000;

  /// Values read from a text, memoised per (mode, key, text).
  static const int numberCacheSize = 512;

  /// Left-out periods a check keeps; the oldest are dropped past it (N).
  static const int maxExcused = 400;

  /// How far back a check judges (M).
  static const int historyYears = 5;

  /// The largest target or threshold a rule holds; a decoded one is clamped
  /// to `0..targetMax`.
  static const int targetMax = 999999;

  /// A strip's slots per scale (the pages spec §2.4, §6), fixed so a step
  /// from a short month or year to a long one never moves a mark (default
  /// C): a week of days, one slot per day from the week start.
  static const int weekDaySlots = DateTime.daysPerWeek;

  /// A month of days: the longest month; slots past a month's length stay
  /// blank.
  static const int monthDaySlots = 31;

  /// A month of weeks by their middle days: the most a month holds.
  static const int monthWeekSlots = 5;

  /// A year of weeks by their middle days, on a check's own page (§3.4):
  /// the most an ISO year holds. The Checks page draws a weekly check's year
  /// as twelve month shares instead.
  static const int yearWeekSlots = 53;

  /// Samplings `CalendarCheckReportService` keeps: a timeframe's spans and a
  /// few history years.
  static const int memoSamplings = 16;

  /// Judged calendar years it keeps: every check's whole history —
  /// `historyYears + 1` calendar years — with one to spare.
  static const int memoYears = maxChecks * (historyYears + 2);

  /// Texts a rule's "containing" filter keeps folded, by text: what one
  /// timeframe's periods re-read for every rule and every check.
  static const int foldedTextCacheSize = 512;
}
