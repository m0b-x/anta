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

  /// A custom pattern, and the unbounded repeats it may hold (K): the forms
  /// past these are the ones Dart's backtracking engine takes minutes on.
  static const int patternMaxLength = 200;
  static const int patternMaxRepeats = 3;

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
}
