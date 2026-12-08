import '../constants/alert_constants.dart';
import '../models/calendar_check_report.dart';
import 'calendar_check_labels.dart';
import 'calendar_check_notice_planner.dart';
import 'digest_notification_content.dart';

/// The words of [fire]'s notification, from [period] — the engine's
/// judgment of its period as of [PlannedCheckNotice.judgedAsOf], the day it
/// fires — and [streak], the check's run as of that day (record §4.11).
///
/// **A notification says what the Checks page's row and the check's page
/// say**: every word comes from [labels], joined as they join. The title is
/// the check's name as its row shows it, on one line; the text is the row's
/// sentence for that one period — a decided one's verdict and count, the
/// streak after a kept period, a running one's count and what is left; under
/// several rules, the lines repeat the verdict and add one line per rule as
/// the period sheet's rule row says it.
///
/// Called by the pass that arms the notice, in the app or away from it,
/// never where the notification is posted: the payload carries these strings
/// and the gateway only places them, so nothing formats a date or a number
/// when it fires. It reuses the digests' [DigestNotificationContent], since
/// the notice rides their path and their payload fields;
/// [DigestNotificationContent.summary] is never set — Android draws it small,
/// in the header, and a check has at most `CheckMetrics.maxRules` lines.
DigestNotificationContent calendarCheckNotificationContent(
  PlannedCheckNotice fire,
  CheckLabels labels, {
  required CheckPeriodResult period,
  int streak = 0,
}) {
  final check = fire.check;
  final today = fire.judgedAsOf;
  final several = check.rules.length != 1 || period.rules.length != 1;
  final text = labels.noticeText(
    period,
    check,
    today: today,
    streak: period.state == CheckPeriodState.kept ? streak : 0,
  );
  return DigestNotificationContent(
    title: checkNoticeTitle(labels.displayName(check)),
    text: text,
    // The expanded notification shows the title and the lines, not the
    // text: the verdict leads them, and no rule line can push it out.
    lines: [
      if (several) ...[
        text,
        for (final result in period.rules.take(kDigestMaxLines - 1))
          labels.noticeRuleLine(result, period, check.period, today: today),
      ],
    ],
  );
}

/// [name] on one line: its line breaks and runs of blanks one space. A
/// restored or pulled row can carry them, where the editor's field cannot.
/// The no-break spaces — U+00A0, U+2007 and U+202F — are left as they are:
/// the derived name binds its parts with them.
String checkNoticeTitle(String name) => name.replaceAll(_breaksAndBlanks, ' ');

/// Every white space `\s` matches but the three no-break spaces, and U+0085,
/// a line break `\s` misses where [String.trim] does not.
final RegExp _breaksAndBlanks = RegExp('(?:[^\\S\xa0\u{2007}\u{202f}]|\x85)+');
