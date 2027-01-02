import 'category_kinds.dart';
import 'form_metrics.dart';
import 'saved_list_name.dart';

/// The limits and the named numbers of calendar checks
/// (`docs/calendar-checks-roadmap.md` §4.14): what the store, the codec, the
/// reader of a number in the text and the notice planner bound, and the
/// checks' own geometry and seeds the two specs name (`pages.md` §6,
/// `sheets.md` §7). A number the app's shared metrics already carry is read
/// from them, never copied here.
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

  /// A custom pattern's length (AI). The seed of any label fits (AU): both
  /// of its forms while the label is at most 68 UTF-16 units once escaped,
  /// and the label-first form alone beyond.
  static const int patternMaxLength = 200;

  /// The largest count a custom pattern's repeat may name (`{n}`,
  /// `{n,m}`): the matcher compiles a counted repeat as that many copies,
  /// so a count is size. A hundred covers any honest "up to so many digits".
  static const int patternMaxCount = 100;

  /// Instructions a compiled custom pattern may hold. One search takes at
  /// most a fixed number of steps per character, set by the program's size
  /// and the depth of its nested repeats, but a scan searches again after
  /// each match, so its cost is not linear in the text: the step budget,
  /// not this, is what ends a hostile pattern. The longest honest pattern
  /// compiles to a few hundred.
  static const int patternMaxProgram = 2000;

  /// Matcher steps a scan may take for each character of the text it reads
  /// before it stops with no value (AT): a count, never a clock, so the
  /// verdict is the same on every device, and per character, so a pass
  /// costs the text it reads. Measured on 2,000 characters of a training
  /// note: `minutes:\s*(\d+…)` 3.5 a character, `(\d+)\s*min` 5.3, the seed
  /// of `minutes` 9, `\w+\s*(\d+)\s*kg` 12.4, a twelve-word repeat
  /// `(\w+\s?){12}x` 68 (137 on unbroken prose). A greedy `.*` behind each
  /// number, `(\d+)(?:.*min)?`, costs some 3.5 a character for each number
  /// on its line and runs out at about eighty in 300 characters. A text
  /// that spends the whole budget takes some 14 ms per 2,000 characters on
  /// a desktop. This bounds one text, and [patternRanOutLimit] a pattern
  /// that runs out; one that stays under its budget is bounded by nothing
  /// but its texts — `(\w+\s?){12}x` read a year of daily prose notes for
  /// 2.3 s — which is why a surface reads in slices (AZ).
  static const int patternStepsPerChar = 256;

  /// The fewest steps a scan is given: on a short text one position can
  /// visit every instruction of a large program, so a budget per character
  /// alone would judge a short text by the program's size.
  static const int patternMinSteps = 4096;

  /// Distinct texts one pattern may run out of budget on in a session
  /// before it is judged too dear for this calendar and its check stops
  /// being judged (AW). A pattern that runs out on every one of five years
  /// of 2,000-character texts cost some 26 s on a desktop; at this limit
  /// the pass scans sixteen of them, about a tenth of a second. The honest
  /// patterns measured above spend at most 12.4 steps of the 256 a
  /// character, the twelve-word repeat 68 to 137: none ran out on the notes
  /// measured.
  static const int patternRanOutLimit = 16;

  /// A rule's "containing" filter.
  static const int containsMaxLength = 60;

  /// The characters of one text a number is read from (record §4.5).
  static const int scanMaxChars = 2000;

  /// Readings of a text, memoised per (mode, key, text) (AT): five years of
  /// a daily event under four rules is 7,304 readings, so the whole history
  /// of two such checks is read once a session. A read taken in slices (AZ)
  /// must fit it, or it is finished in one piece.
  static const int numberCacheSize = 16384;

  /// Left-out periods a check keeps; the oldest are dropped past it (N).
  static const int maxExcused = 400;

  /// How far back a check judges (M).
  static const int historyYears = 5;

  /// The days of a leap year: the most periods a daily check's year holds,
  /// what its streak, share and year tallies are sized by.
  static const int daysInLeapYear = 366;

  /// The whole a share kept is written against: the Kept row's "78 %".
  static const int percent = 100;

  /// The first count a locale groups ("1,000"): from it "N more by …" is
  /// written through the amount's key, whose figure the labels group.
  static const int groupedFrom = 1000;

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

  /// Samplings `CalendarCheckReportService` keeps: a page reads its
  /// timeframe and, for the streaks, the current year and five more — each
  /// as a calendar-year span and a week-aligned one.
  static const int memoSamplings = 32;

  /// Judged periods it keeps across its history years — a bound by weight,
  /// since a daily check's year holds 366 periods and a yearly one's one.
  static const int memoPeriods = 20000;

  /// How long the Checks page's bloc reads its list and its streaks before
  /// it lets a frame draw (AX, AZ): a quarter of a 60 Hz frame, so a step
  /// pressed meanwhile is handled within a frame. A slice may run over by
  /// one text: it always scans one text it has not read before, however
  /// long a pattern takes on it.
  static const Duration readSlice = Duration(milliseconds: 4);

  /// How long the Checks page has been reading a list before its band's
  /// count line says so (BF): a read is over within a frame or two on
  /// almost every calendar, and a cue that flashed on every step would be
  /// noise.
  static const Duration readingCueDelay = Duration(milliseconds: 500);

  /// Texts a rule's "containing" filter keeps folded, by text: what one
  /// timeframe's periods re-read for every rule and every check.
  static const int foldedTextCacheSize = 512;

  /// The characters those folded texts may hold together. The keys are the
  /// app's own strings, held anyway; the values are the folded copies, the
  /// memo's whole cost — and since the filter reads a text whole, one text
  /// can be long. About what the count bound allowed while texts were cut
  /// to `scanMaxChars`; one text longer than this is still kept, alone.
  static const int foldedTextCacheChars = foldedTextCacheSize * 2048;

  /// A strip's tile height (`pages.md` §6): the year strip's
  /// `yearTileHeight`, named for checks.
  static const double markHeight = 16;

  /// How high a mark of a check's strip answers the pointer on the Mac, the
  /// tile in its middle: the air the strip row has over and under it, so the
  /// row is no taller for it.
  static const double stripTargetHeight = 28;

  /// A missed mark's stub on the tile's bottom edge, and a month share's
  /// floor (`pages.md` §6): as tall as a meter, so a missed period reads as
  /// the meter it would have filled.
  static const double missedMarkHeight = FormMetrics.meterHeight;

  /// The left-out bar across a tile's middle (`pages.md` §6).
  static const double excusedMarkThickness = 2;

  /// The running period's ring, stroked inside its tile (`pages.md` §6).
  static const double runningRingWidth = 2;

  /// The ring of a period after today (`pages.md` §6).
  static const double futureRingWidth = 1;

  /// The narrowest tile that still holds the running ring (`pages.md` §6);
  /// under it the running mark is a 1 dp ring and a tick in the axis gap.
  static const double ringMinTileWidth = 8;

  /// The running tick's height in the axis gap (`pages.md` §6).
  static const double runningTickHeight = 2;

  /// The smallest a year axis scales a month's short name to before it
  /// writes the month's letter instead (DJ): a fifth smaller still reads as
  /// the axis's type, where a letter names June and July alike.
  static const double yearAxisMinScale = 0.8;

  /// A meter's fill when quiet — a paused check's, a period left out — on
  /// the Checks page's rows, a rule row and a year's period rows. Text's
  /// [FormMetrics.switchedOffTextAlpha] (0.72) leaves `primary` over the
  /// track at 2.96 : 1 in light, under the 3 : 1 a graphic needs; 0.76 is
  /// the lowest step of 0.02 that reads 3.1 : 1 in both themes (3.18 light,
  /// 4.88 dark) and still lighter than a full fill (4.97 and 7.20).
  static const double quietMeterAlpha = 0.76;

  /// Caption layouts the Checks page keeps (BC), one per distinct set of a
  /// row's templates at one width, scale, style and direction: twice
  /// [maxChecks], so a page of checks that all differ survives a step to a
  /// timeframe whose templates differ again, and stepping back lays out
  /// nothing.
  static const int captionLayoutCacheSize = 2 * maxChecks;

  /// The air between a running month share's ring and its track (BD 1): a
  /// `primary` ring on a full `primary` fill is no ring, so the share draws
  /// inside the ring by this much and "now" stays told on a month kept so
  /// far.
  static const double runningKeylineWidth = 1;

  /// A name's length from which its counter shows (`sheets.md` §7), as the
  /// digest's name does.
  static const int nameCounterFrom = 50;

  /// Lines the name field's derived hint may take (`sheets.md` §7, T): one,
  /// ending in an ellipsis, so the row is as tall empty as with a one-line
  /// name typed — a hint never sets the row's height, and the first
  /// character or a cleared name moves nothing below. The field's
  /// accessible name stays the whole hint.
  static const int nameHintMaxLines = 1;

  /// Lines an editor rule row's caption may take (`sheets.md` §7).
  static const int ruleCaptionMaxLines = 2;

  /// Lines the rule sheet's read-back may take (`sheets.md` §7).
  static const int readBackMaxLines = 3;

  /// Characters of a "containing" filter quoted inside a rule's sentence,
  /// clipped with "…" past it (`sheets.md` §7, V): the whole 60 made a
  /// four-line read-back.
  static const int containsSentenceChars = 24;

  /// The widest target or threshold, what the box is sized by
  /// (`sheets.md` §7).
  static const String targetTemplate = '999999.99';

  /// Digits before the decimal mark of a target ([targetMax]'s).
  static const int targetMaxDigits = 6;

  /// Decimals a target of hours or of the text number keeps, and a figure
  /// of the text number shows (`sheets.md` §7).
  static const int targetDecimals = 2;

  /// The − / + step of times, days, missed, tasks, the text number and the
  /// threshold (`sheets.md` §7).
  static const int targetStep = 1;

  /// The − / + step of minutes.
  static const int targetStepMinutes = 5;

  /// The − / + step of hours.
  static const double targetStepHours = 0.5;

  /// A new rule's target (`sheets.md` §7).
  static const int targetSeed = 1;

  /// The target the first visit to minutes seeds.
  static const int targetSeedMinutes = 30;

  /// A new text number's threshold.
  static const int thresholdSeed = 30;

  /// Rows the number sheet's preview lists (`sheets.md` §7).
  static const int previewRows = 3;

  /// The widest count the preview's section label keeps room for: 27
  /// events a day for a year would pass it, and past it the label only
  /// wraps. A threshold's ceiling in its place reserved lines at a large
  /// text scale that no calendar's count ever draws.
  static const int previewCountTemplate = 9999;

  /// The counts the section label is sized by, up to [previewCountTemplate]:
  /// of each length the widest, and the one ending in 19. The label's lines
  /// do not follow the count's width — a wide count can break a long word
  /// inside it and take fewer lines than a narrower one that wraps it whole —
  /// and Romanian writes 2–19 shorter ("19 găsite", "20 de găsite"): at 2.0
  /// its 12 takes three lines where 9999 takes two.
  static const List<int> previewCountTemplates = [
    1,
    19,
    99,
    119,
    999,
    1019,
    previewCountTemplate,
  ];

  /// How long the number sheet's preview waits on typing before it
  /// recomputes (`sheets.md` §7, record §4.5).
  static const Duration previewDebounce = Duration(milliseconds: 250);

  /// The local minute a result is seeded at when switched on the first time
  /// (`sheets.md` §7): 20:00.
  static const int resultSeedMinute = 1200;

  /// The local minute a reminder is seeded at when switched on the first
  /// time: 18:00.
  static const int reminderSeedMinute = 1080;

  /// A reminder's first days before the period's end, clamped to the period.
  static const int reminderSeedOffset = 2;

  /// The reminder's widest days before (`sheets.md` §7): a year's.
  /// `CheckNotice.maxReminderOffset` reads it.
  static const int reminderMaxOffset = 30;

  /// A month's widest days before: its shortest length, February's, less
  /// one (AH), so every month's reminder falls inside that month — with 30,
  /// a February reminder landed beside January's result.
  static const int reminderMonthMaxOffset = 27;

  /// The most days a custom period counts (record §11.3.11); [everyMaxOf]
  /// reads the four ceilings by unit.
  static const int everyMaxDays = 999;

  /// The most weeks a custom period counts.
  static const int everyMaxWeeks = 99;

  /// The most months a custom period counts.
  static const int everyMaxMonths = 99;

  /// The most years a custom period counts.
  static const int everyMaxYears = 10;

  /// The longest a one-time timeframe runs (EV), some ten years; the editor
  /// holds Save past it, a decoded one is still read.
  static const int onceMaxDays = 3660;

  /// How far past today the editor offers a check's last day.
  static const int untilMaxYears = 10;

  /// The months "A duration…" is seeded with (EX): "for the next 3 months".
  static const int durationSeedMonths = 3;

  /// The count Custom… is seeded with when the check has none of its own:
  /// the smallest that is not a calendar unit.
  static const int everySeed = 2;

  /// The ceiling of a custom period's count of [unit]s; a decoded count
  /// above it is clamped to it.
  static int everyMaxOf(TargetPeriod unit) => switch (unit) {
    TargetPeriod.day => everyMaxDays,
    TargetPeriod.week => everyMaxWeeks,
    TargetPeriod.month => everyMaxMonths,
    TargetPeriod.year => everyMaxYears,
  };

  /// The widest count the length sheet's field holds, in digits
  /// ([everyMaxDays]): what its stepper is sized by (`timeframes.md` §3).
  static const String lengthTemplate = '999';

  /// The digits the length sheet's field takes. A count above its unit's
  /// ceiling can so be typed; the sheet then holds Done, never rewrites it.
  static const int lengthMaxDigits = 3;

  /// The most lines the editor's Period read-back draws (`timeframes.md`
  /// §2). A guard only: the slot is sized by its candidates, and none needs
  /// more in any language at text scale 2.0.
  static const int periodReadBackMaxLines = 4;

  /// A count of days before that the notice sheet's read-back templates
  /// measure besides 0, 1 and each ceiling: Romanian words a count apart
  /// from 1 and from 20 on ("19 zile", "20 de zile"), so every plural form
  /// of the days before sizes the read-back's slot.
  static const int reminderManyDays = 19;

  /// The days before the editor's Result and Reminder rows are sized over
  /// besides each period's ceiling (EJ): "The last day", then one of each
  /// plural class en, de and ro write the count in, at one digit and at two
  /// — 1 "zi", 2 "zile", 20 "de zile".
  static const List<int> noticeTemplateDays = [0, 1, 2, 20];

  /// The times those rows are sized over (EJ): a two-digit hour of the
  /// morning and one of the evening, 10:00 and 22:00, which are as wide as
  /// any other time on either clock — figures are tabular, and a 12-hour
  /// clock's two marks both stand in.
  static const List<int> noticeTemplateMinutes = [600, 1320];

  /// How many of those values, the widest by measure, lay the two rows out
  /// unseen under each label beside "Off" to reserve their height (EJ, EP):
  /// every value is measured for the rows' form, but only these are rows.
  /// Not the longest by characters: a character is no measure of a width,
  /// and German at 1.5 wrapped a 21-character value the three chosen at 22
  /// did not.
  static const int noticeSizedValues = 3;
}
