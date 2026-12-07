import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';

/// The result models carry the two rules every page reads the same way:
/// how a value meets its rule and how full the meter is.
void main() {
  CheckRuleResult result(
    num? value, {
    num target = 5,
    CheckComparison comparison = CheckComparison.atLeast,
  }) => CheckRuleResult(
    rule: CheckRule(target: target, comparison: comparison),
    value: value,
    target: target,
    state: CheckRuleState.open,
  );

  test('a value meets its rule within 1e-9; no value meets nothing', () {
    expect(result(5 - 1e-10).satisfied, isTrue);
    expect(result(4.99).satisfied, isFalse);
    expect(
      result(5 + 1e-10, comparison: CheckComparison.atMost).satisfied,
      isTrue,
    );
    expect(result(null).satisfied, isFalse);
    expect(result(null, comparison: CheckComparison.atMost).satisfied, isFalse);
  });

  test('the meter: value over target, clamped, full at an at-most limit', () {
    expect(result(2).fraction, 0.4);
    expect(result(9).fraction, 1);
    expect(result(null).fraction, 0);
    expect(
      result(3, target: 1, comparison: CheckComparison.atMost).fraction,
      1,
    );
    expect(result(0, target: 0).fraction, 1);
  });

  test('a month share and a decided period', () {
    const share = CheckMonthShare(
      month: 3,
      kept: 3,
      decided: 4,
      running: false,
      afterToday: false,
      beforeStart: false,
    );
    expect(share.share, 0.75);
    final period = CheckPeriodResult(
      start: DateTime.utc(2026, 3, 2),
      end: DateTime.utc(2026, 3, 8),
      state: CheckPeriodState.kept,
      running: true,
      rules: const [],
      fraction: 1,
    );
    expect(period.decided, isTrue);
  });
}
