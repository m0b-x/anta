import '../models/calendar_check_report.dart';
import 'calendar_check_labels.dart';
import 'calendar_check_notice_planner.dart';
import 'digest_notification_content.dart';

/// The words of [fire]'s notification, from [period] — the engine's
/// judgment of its period as of [PlannedCheckNotice.judgedAsOf] — and
/// [streak], the check's run as of that day (record §4.11).
///
/// **A notification says what the Checks page's row and the check's page
/// say**: every word comes from [labels], joined as they join. The title is
/// the check's name as its row shows it; the text is the row's sentence for
/// that one period — a closed one's verdict and count, the streak after a
/// kept period, a running one's count and what is left; under several rules,
/// one line per rule as the period sheet's rule row says it.
///
/// Called by the pass that arms the notice, in the app or away from it,
/// never where the notification is posted: the payload carries these strings
/// and the gateway only places them, so nothing formats a date or a number
/// when it fires. It reuses the digests' [DigestNotificationContent], since
/// the notice rides their path and their payload fields;
/// [DigestNotificationContent.summary] is never set — a check has at most
/// `CheckMetrics.maxRules` lines.
DigestNotificationContent calendarCheckNotificationContent(
  PlannedCheckNotice fire,
  CheckLabels labels, {
  required CheckPeriodResult period,
  int streak = 0,
}) {
  final check = fire.check;
  final today = fire.judgedAsOf;
  final several = check.rules.length != 1 || period.rules.length != 1;
  return DigestNotificationContent(
    title: labels.displayName(check),
    text: labels.noticeText(
      period,
      check,
      today: today,
      streak: period.state == CheckPeriodState.kept ? streak : 0,
    ),
    lines: [
      if (several)
        for (final result in period.rules)
          labels.noticeRuleLine(result, period, check.period, today: today),
    ],
  );
}
