import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/utils/calendar_check_row_state.dart';

void main() {
  final created = DateTime.utc(2026, 1, 1);
  CalendarCheck check({bool enabled = true}) => CalendarCheck(
    id: 'c1',
    rules: const [CheckRule(target: 5)],
    enabled: enabled,
    createdAt: created,
  );

  CheckPeriodResult period({
    CheckPeriodState state = CheckPeriodState.open,
    bool running = true,
    CheckHint hint = CheckHint.none,
  }) => CheckPeriodResult(
    start: DateTime.utc(2026, 11, 30),
    end: DateTime.utc(2026, 12, 6),
    state: state,
    running: running,
    hint: hint,
    rules: const [],
    fraction: 0,
  );

  CheckSummary summary(
    CheckPeriodResult? focus, {
    bool enabled = true,
    CheckBlock? block,
  }) => CheckSummary(
    check: check(enabled: enabled),
    block: block,
    since: DateTime.utc(2026, 1, 1),
    periods: [?focus],
    focus: focus,
  );

  const one = CheckRowForm.onePeriod;

  group('1. a block says itself and wins over a pause', () {
    for (final (block, state) in const [
      (CheckBlock.needsCategory, CheckRowState.needsCategory),
      (CheckBlock.pattern, CheckRowState.badPattern),
      (CheckBlock.slowPattern, CheckRowState.slowPattern),
      (CheckBlock.unreadable, CheckRowState.newerVersion),
    ]) {
      test('$block', () {
        expect(checkRowStateOf(summary(null, block: block), one), state);
        expect(
          checkRowStateOf(summary(null, block: block, enabled: false), one),
          state,
        );
      });
    }
  });

  test('2. a paused check is paused, listed or not', () {
    expect(
      checkRowStateOf(summary(period(), enabled: false), one),
      CheckRowState.paused,
    );
    expect(
      checkRowStateOf(summary(null, enabled: false), CheckRowForm.marks),
      CheckRowState.paused,
    );
  });

  group('3. one period wears its own state', () {
    for (final (focus, state) in [
      (
        period(state: CheckPeriodState.kept, running: false),
        CheckRowState.kept,
      ),
      (period(state: CheckPeriodState.kept), CheckRowState.kept),
      (
        period(state: CheckPeriodState.missed, running: false),
        CheckRowState.missed,
      ),
      (period(state: CheckPeriodState.missed), CheckRowState.missed),
      (
        period(state: CheckPeriodState.excused, running: false),
        CheckRowState.notCounted,
      ),
      (period(), CheckRowState.open),
      (period(hint: CheckHint.onCourse), CheckRowState.onCourse),
      (period(hint: CheckHint.behind), CheckRowState.behind),
    ]) {
      test('${focus.state} running ${focus.running} ${focus.hint}', () {
        expect(checkRowStateOf(summary(focus), one), state);
      });
    }
  });

  test('4. several periods wear the running one, and none when past', () {
    for (final form in const [CheckRowForm.marks, CheckRowForm.monthShares]) {
      expect(
        checkRowStateOf(summary(period(hint: CheckHint.behind)), form),
        CheckRowState.behind,
      );
      expect(
        checkRowStateOf(summary(period(state: CheckPeriodState.kept)), form),
        CheckRowState.kept,
      );
      expect(
        checkRowStateOf(
          summary(period(state: CheckPeriodState.kept, running: false)),
          form,
        ),
        isNull,
      );
    }
  });

  test('5. nothing listed has no state', () {
    expect(checkRowStateOf(summary(null), one), isNull);
    expect(checkRowStateOf(summary(null), CheckRowForm.marks), isNull);
  });

  group('6. a check that has ended (EW, FE)', () {
    CheckSummary ended({
      CheckPeriodResult? listed,
      CheckPeriodResult? focus,
      bool once = false,
      bool enabled = true,
      CheckBlock? block,
    }) => CheckSummary(
      check: CalendarCheck(
        id: 'e',
        period: once ? TargetPeriod.day : TargetPeriod.week,
        once: once,
        rules: const [CheckRule(target: 5)],
        start: CheckStart.date,
        startDay: DateTime.utc(2026, 10, 1),
        endDay: DateTime.utc(2026, 10, 31),
        enabled: enabled,
        createdAt: created,
      ),
      block: block,
      periods: [?listed],
      focus: focus ?? listed,
      until: DateTime.utc(2026, 11, 1),
      ended: true,
    );

    test('past its end it is ended, paused or not, in every form', () {
      for (final enabled in [true, false]) {
        for (final form in CheckRowForm.values) {
          expect(
            checkRowStateOf(ended(enabled: enabled), form),
            CheckRowState.ended,
            reason: '$enabled $form',
          );
        }
      }
    });

    test('a one-time check keeps its verdict past its end', () {
      expect(
        checkRowStateOf(
          ended(
            once: true,
            focus: period(state: CheckPeriodState.kept, running: false),
          ),
          one,
        ),
        CheckRowState.kept,
      );
      expect(
        checkRowStateOf(
          ended(
            once: true,
            enabled: false,
            focus: period(state: CheckPeriodState.missed, running: false),
          ),
          one,
        ),
        CheckRowState.missed,
      );
    });

    test('over a timeframe holding its periods it wears its shape\'s state; '
        'a block still wins', () {
      final kept = period(state: CheckPeriodState.kept, running: false);
      expect(checkRowStateOf(ended(listed: kept), one), CheckRowState.kept);
      expect(checkRowStateOf(ended(listed: kept), CheckRowForm.marks), isNull);
      expect(
        checkRowStateOf(ended(block: CheckBlock.needsCategory), one),
        CheckRowState.needsCategory,
      );
    });
  });
}
