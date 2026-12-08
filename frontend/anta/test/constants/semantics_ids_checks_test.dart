import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/calendar_check.dart';

/// The checks' ids (`docs/calendar-checks-specs/pages.md` §7.1, `sheets.md`
/// §8) are a contract with the device flows: a dynamic one spells its
/// argument as the specs write it, and no fixed one repeats another id of
/// `SemanticsIds`, which a flow would then reach twice.
void main() {
  test('the dynamic ids spell their argument as the specs write it', () {
    expect(SemanticsIds.checksRow('c1'), 'checks-row-c1');
    expect(SemanticsIds.checkDetailRule(0), 'check-detail-rule-0');
    expect(
      SemanticsIds.checkDetailPeriod(DateTime.utc(2026, 3, 2)),
      'check-detail-period-2026-03-02',
    );
    expect(SemanticsIds.checkPeriodRule(1), 'check-period-rule-1');
    expect(
      SemanticsIds.checkPeriodSample(1, 'e9', DateTime.utc(2026, 12, 6)),
      'check-period-sample-1-e9-2026-12-06',
    );
    expect(SemanticsIds.checkPeriodEmpty(2), 'check-period-empty-2');
    expect(SemanticsIds.checkEditorRule(3), 'check-editor-rule-3');
    expect(
      [
        for (final m in CheckMatch.values)
          SemanticsIds.checkEditorMatchItem(m.name),
      ],
      ['check-editor-match-all', 'check-editor-match-any'],
    );
    expect(
      [
        for (final p in TargetPeriod.values)
          SemanticsIds.checkEditorPeriodItem(p.name),
      ],
      [
        'check-editor-period-day',
        'check-editor-period-week',
        'check-editor-period-month',
        'check-editor-period-year',
      ],
    );
    expect(
      [
        for (final s in CheckStart.values)
          SemanticsIds.checkEditorStartItem(s.name),
      ],
      [
        'check-editor-start-firstEvent',
        'check-editor-start-created',
        'check-editor-start-date',
      ],
    );
    expect(
      [
        for (final m in CheckMeasure.values)
          SemanticsIds.checkRuleMeasureItem(m.name),
      ],
      [
        'check-rule-measure-times',
        'check-rule-measure-days',
        'check-rule-measure-hours',
        'check-rule-measure-minutes',
        'check-rule-measure-missed',
        'check-rule-measure-tasks',
        'check-rule-measure-number',
      ],
    );
    expect(
      [
        for (final u in CheckNumberUse.values)
          SemanticsIds.checkNumberUseItem(u.name),
      ],
      [
        'check-number-use-total',
        'check-number-use-average',
        'check-number-use-highest',
        'check-number-use-lowest',
        'check-number-use-timesAtLeast',
        'check-number-use-timesAtMost',
      ],
    );
    expect(
      [
        SemanticsIds.checkNoticeResultWhenItem(0),
        SemanticsIds.checkNoticeResultWhenItem(1),
      ],
      ['check-notice-result-when-0', 'check-notice-result-when-1'],
    );
  });

  test('no fixed checks id repeats another id', () {
    final source = File('lib/constants/semantics_ids.dart').readAsStringSync();
    final fixed = [
      for (final match in RegExp(
        r"static const String \w+\s*=\s*'([^'$]*)';",
      ).allMatches(source))
        match.group(1)!,
    ];
    final checks = fixed.where(
      (id) =>
          id.startsWith('checks-') ||
          id.startsWith('check-') ||
          id == 'calendar-checks-open' ||
          id == 'drawer-calendar-checks',
    );
    expect(checks.length, greaterThan(70));
    for (final id in checks) {
      expect(
        fixed.where((other) => other == id).length,
        1,
        reason: '$id is declared twice',
      );
    }
    expect(SemanticsIds.checkRuleReadBack, 'check-rule-read-back');
    expect(SemanticsIds.checksNavTitle, 'checks-nav-title');
  });
}
