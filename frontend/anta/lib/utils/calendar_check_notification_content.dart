import '../constants/alert_constants.dart';
import '../models/calendar_check.dart';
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
    title: checkNoticeTitleOf(check, labels),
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

/// The check's own name as [checkNoticeTitle] writes it; a name with
/// nothing left once folded — zero-width characters and blanks alone — is
/// no name, and the title is the one a check with no name takes. The
/// scheduler's title when the rest of the words fail is this one too.
String checkNoticeTitleOf(CalendarCheck check, CheckLabels labels) {
  final own = checkNoticeTitle(check.name);
  if (own.isNotEmpty) return own;
  return checkNoticeTitle(labels.displayName(check.copyWith(name: '')));
}

/// [name] on one line: a run of blanks that holds a line break or an
/// ordinary space is one space, and the zero-width characters are gone — a
/// restored or pulled row can carry them, where the editor's field cannot.
/// A run of no-break spaces alone — U+00A0, U+2007 and U+202F — is left as
/// it is: the derived name binds its parts with them. One beside an
/// ordinary blank binds nothing, so it folds with the run. Trimmed after
/// the fold, so a blank that stood beside a dropped character goes too.
String checkNoticeTitle(String name) => name
    .replaceAll(_zeroWidth, '')
    .replaceAllMapped(
      _blanks,
      (match) => _noBreakOnly.hasMatch(match[0]!) ? match[0]! : ' ',
    )
    .trim();

/// U+200B and U+FEFF: nothing to see, and a notification draws U+FEFF as a
/// space. The joiners stay, since an emoji is built with them.
final RegExp _zeroWidth = RegExp('[\u{200b}\u{feff}]');

/// Every white space `\s` matches, and U+0085, a line break `\s` misses
/// where [String.trim] does not.
final RegExp _blanks = RegExp('[\\s\x85]+');

final RegExp _noBreakOnly = RegExp('^[\xa0\u{2007}\u{202f}]+\$');
