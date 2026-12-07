import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/report_metrics.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/widgets/calendar_check_strip.dart';

/// The marks of a check's row (`docs/calendar-checks-specs/pages.md` §2.6):
/// the tile grid on physical pixels, every mark kind's shape, the month
/// shares, the paused dim and what repaints.
void main() {
  final scheme = AppTheme.light().colorScheme;

  /// The text column of a check row at a 360-wide page: 360 less the
  /// group's two insets, the row's text inset and its end padding.
  const column = 300.0;

  Finder painted() => find.descendant(
    of: find.byType(CalendarCheckStrip),
    matching: find.byType(CustomPaint),
  );

  Future<void> pump(
    WidgetTester tester,
    List<CheckMark> marks, {
    required int slots,
    bool dimmed = false,
    double ratio = 3.0,
  }) async {
    tester.view.devicePixelRatio = ratio;
    tester.view.physicalSize = Size(360 * ratio, 200 * ratio);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Center(
          child: SizedBox(
            width: column,
            child: CalendarCheckStrip(
              marks: marks,
              slots: slots,
              dimmed: dimmed,
            ),
          ),
        ),
      ),
    );
  }

  Rect tile(int slot, int slots, {double ratio = 3.0}) =>
      CalendarCheckStripPainter.tileOf(
        slot,
        slots: slots,
        size: const Size(column, CheckMetrics.markHeight),
        devicePixelRatio: ratio,
      );

  RRect rounded(Rect rect) => RRect.fromRectAndRadius(
    rect,
    const Radius.circular(ReportMetrics.whenCellRadius),
  );

  group('geometry', () {
    for (final ratio in [2.625, 3.0]) {
      for (final (slots, width) in [
        (CheckMetrics.weekDaySlots, 41.1),
        (CheckMetrics.monthWeekSlots, 58.4),
        (DateTime.monthsPerYear, 23.2),
        (CheckMetrics.monthDaySlots, 7.7),
      ]) {
        test('$slots slots at $ratio: tiles $width dp wide, every edge on a '
            'physical pixel, even gaps', () {
          double? gap;
          for (var slot = 0; slot < slots; slot++) {
            final rect = tile(slot, slots, ratio: ratio);
            expect(rect.width, closeTo(width, 0.5), reason: 'slot $slot');
            for (final edge in [rect.left, rect.right, rect.bottom]) {
              expect(
                (edge * ratio - (edge * ratio).roundToDouble()).abs(),
                lessThan(1e-6),
                reason: 'slot $slot edge $edge',
              );
            }
            expect(rect.height, CheckMetrics.markHeight);
            if (slot > 0) {
              final between =
                  rect.left - tile(slot - 1, slots, ratio: ratio).right;
              gap ??= between;
              expect(between, closeTo(gap, 1e-9), reason: 'slot $slot');
              expect(between, greaterThanOrEqualTo(1 / ratio));
            }
          }
          // The last edge rounds to the nearest pixel, as the year strip's
          // does: never more than half a physical pixel past the column.
          expect(
            tile(slots - 1, slots, ratio: ratio).right,
            lessThanOrEqualTo(column + 0.5 / ratio + 1e-9),
          );
        });
      }
    }

    test('a slot keeps its rect from a 4-week month to a 5-week one, and from '
        'February to March', () {
      const weekStart = DateTime.monday;
      final weekly = CalendarCheckPeriods(
        TargetPeriod.week,
        weekStart: weekStart,
      );
      final daily = CalendarCheckPeriods(
        TargetPeriod.day,
        weekStart: weekStart,
      );
      final today = DateTime.utc(2026, 12, 7);
      final february = CheckTimeframe.holding(
        CheckScale.month,
        DateTime.utc(2026, 2, 10),
        weekStart: weekStart,
      );
      final march = february.stepped(1);
      final april = march.stepped(1);
      // March 2026 lists four weeks by their middle days, April five.
      expect(march.periodsIn(weekly, today: today), hasLength(4));
      expect(april.periodsIn(weekly, today: today), hasLength(5));
      final weekSlots = CheckTimeframe.slotsOf(
        TargetPeriod.week,
        CheckScale.month,
      )!;
      final daySlots = CheckTimeframe.slotsOf(
        TargetPeriod.day,
        CheckScale.month,
      )!;
      expect(weekSlots, CheckMetrics.monthWeekSlots);
      expect(daySlots, CheckMetrics.monthDaySlots);

      final marchWeeks = march.periodsIn(weekly, today: today);
      final aprilWeeks = april.periodsIn(weekly, today: today);
      for (var i = 0; i < marchWeeks.length; i++) {
        expect(
          tile(march.slotOf(weekly, marchWeeks[i], today: today), weekSlots),
          tile(april.slotOf(weekly, aprilWeeks[i], today: today), weekSlots),
          reason: 'week ${i + 1}',
        );
      }
      expect(
        tile(
          february.slotOf(daily, DateTime.utc(2026, 2, 10), today: today),
          daySlots,
        ),
        tile(
          march.slotOf(daily, DateTime.utc(2026, 3, 10), today: today),
          daySlots,
        ),
      );
    });
  });

  group('marks', () {
    testWidgets('kept is a full tile in primary', (tester) async {
      await pump(tester, const [CheckMark(2, CheckMarkKind.kept)], slots: 7);
      expect(
        painted(),
        paints..rrect(rrect: rounded(tile(2, 7)), color: scheme.primary),
      );
    });

    testWidgets('missed is a stub on the bottom edge in onSurfaceVariant', (
      tester,
    ) async {
      await pump(tester, const [CheckMark(0, CheckMarkKind.missed)], slots: 7);
      final rect = tile(0, 7);
      expect(
        painted(),
        paints..rrect(
          rrect: RRect.fromLTRBR(
            rect.left,
            rect.bottom - CheckMetrics.missedMarkHeight,
            rect.right,
            rect.bottom,
            const Radius.circular(ReportMetrics.whenCellRadius),
          ),
          color: scheme.onSurfaceVariant,
        ),
      );
    });

    testWidgets('left out is a bar across the middle in outline', (
      tester,
    ) async {
      await pump(tester, const [CheckMark(1, CheckMarkKind.leftOut)], slots: 7);
      final rect = tile(1, 7);
      final top = (rect.height - CheckMetrics.excusedMarkThickness) / 2;
      expect(
        painted(),
        paints..rect(
          rect: Rect.fromLTRB(
            rect.left,
            top,
            rect.right,
            top + CheckMetrics.excusedMarkThickness,
          ),
          color: scheme.outline,
        ),
      );
    });

    testWidgets('after today is a 1 dp ring in outline', (tester) async {
      await pump(tester, const [CheckMark(6, CheckMarkKind.future)], slots: 7);
      expect(
        painted(),
        paints..rrect(
          rrect: rounded(tile(6, 7)).deflate(CheckMetrics.futureRingWidth / 2),
          color: scheme.outline,
          style: PaintingStyle.stroke,
          strokeWidth: CheckMetrics.futureRingWidth,
        ),
      );
    });

    testWidgets('the running period is a 2 dp ring in primary', (tester) async {
      await pump(tester, const [CheckMark(3, CheckMarkKind.running)], slots: 7);
      expect(
        painted(),
        paints..rrect(
          rrect: rounded(tile(3, 7)).deflate(CheckMetrics.runningRingWidth / 2),
          color: scheme.primary,
          style: PaintingStyle.stroke,
          strokeWidth: CheckMetrics.runningRingWidth,
        ),
      );
    });

    testWidgets('under a tile narrower than ringMinTileWidth the running mark '
        'is a 1 dp ring and a tick in the axis gap', (tester) async {
      const slots = CheckMetrics.monthDaySlots;
      final rect = tile(9, slots);
      expect(rect.width, lessThan(CheckMetrics.ringMinTileWidth));
      await pump(tester, const [
        CheckMark(9, CheckMarkKind.running),
      ], slots: slots);
      final top =
          rect.bottom +
          (ReportMetrics.yearAxisPadding - CheckMetrics.runningTickHeight) / 2;
      expect(
        painted(),
        paints
          ..rrect(
            rrect: rounded(rect).deflate(CheckMetrics.futureRingWidth / 2),
            color: scheme.primary,
            strokeWidth: CheckMetrics.futureRingWidth,
          )
          ..rect(
            rect: Rect.fromLTRB(
              rect.left,
              top,
              rect.right,
              top + CheckMetrics.runningTickHeight,
            ),
            color: scheme.primary,
          ),
      );
    });

    testWidgets('a blank slot draws nothing', (tester) async {
      await pump(tester, const [], slots: 7);
      expect(painted(), paintsNothing);
    });
  });

  group('month shares', () {
    testWidgets('the track, filled from the bottom by the kept share', (
      tester,
    ) async {
      await pump(tester, const [
        CheckMark.share(4, share: 0.5, decided: true),
      ], slots: 12);
      final rect = tile(4, 12);
      expect(
        painted(),
        paints
          ..rrect(rrect: rounded(rect), color: scheme.rowDivider)
          ..rect(
            rect: Rect.fromLTRB(
              rect.left,
              rect.bottom - rect.height / 2,
              rect.right,
              rect.bottom,
            ),
            color: scheme.primary,
          ),
      );
    });

    testWidgets('a small share is never lower than the missed stub', (
      tester,
    ) async {
      await pump(tester, const [
        CheckMark.share(0, share: 0.05, decided: true),
      ], slots: 12);
      final rect = tile(0, 12);
      expect(
        painted(),
        paints..rect(
          rect: Rect.fromLTRB(
            rect.left,
            rect.bottom - CheckMetrics.missedMarkHeight,
            rect.right,
            rect.bottom,
          ),
          color: scheme.primary,
        ),
      );
    });

    testWidgets('decided with none kept: the missed stub on the track; the '
        'running month adds its ring', (tester) async {
      await pump(tester, const [
        CheckMark.share(11, share: 0, decided: true, running: true),
      ], slots: 12);
      final rect = tile(11, 12);
      expect(
        painted(),
        paints
          ..rrect(rrect: rounded(rect), color: scheme.rowDivider)
          ..rrect(color: scheme.onSurfaceVariant)
          ..rrect(
            rrect: rounded(rect).deflate(CheckMetrics.runningRingWidth / 2),
            color: scheme.primary,
            strokeWidth: CheckMetrics.runningRingWidth,
          ),
      );
      expect(painted(), isNot(paints..rect(color: scheme.primary)));
    });

    test('listOf: a month after today is the future ring, one before the '
        'start nothing', () {
      final check = CalendarCheck(
        id: 'c',
        period: TargetPeriod.week,
        rules: const [CheckRule(target: 3)],
        createdAt: DateTime.utc(2026),
      );
      final year = CheckTimeframe.holding(
        CheckScale.year,
        DateTime.utc(2026, 6, 1),
        weekStart: DateTime.monday,
      );
      final marks = CheckMark.listOf(
        CheckSummary(
          check: check,
          monthShares: const [
            CheckMonthShare(
              month: 1,
              kept: 0,
              decided: 0,
              running: false,
              afterToday: false,
              beforeStart: true,
            ),
            CheckMonthShare(
              month: 2,
              kept: 3,
              decided: 4,
              running: false,
              afterToday: false,
              beforeStart: false,
            ),
            CheckMonthShare(
              month: 3,
              kept: 0,
              decided: 0,
              running: false,
              afterToday: true,
              beforeStart: false,
            ),
          ],
        ),
        year,
        today: DateTime.utc(2026, 2, 20),
        weekStart: DateTime.monday,
      );
      expect(marks, const [
        CheckMark.share(1, share: 0.75, decided: true),
        CheckMark(2, CheckMarkKind.future),
      ]);
    });
  });

  testWidgets('dimmed draws the kept and share fills at the switched-off '
      'alpha and every other mark at full ink', (tester) async {
    await pump(
      tester,
      const [
        CheckMark(0, CheckMarkKind.kept),
        CheckMark(1, CheckMarkKind.missed),
      ],
      slots: 7,
      dimmed: true,
    );
    final faded = scheme.primary.withValues(
      alpha: scheme.primary.a * FormMetrics.switchedOffTextAlpha,
    );
    expect(
      painted(),
      paints
        ..rrect(rrect: rounded(tile(0, 7)), color: faded)
        ..rrect(color: scheme.onSurfaceVariant),
    );
  });

  testWidgets('never spoken, repaints alone', (tester) async {
    await pump(tester, const [CheckMark(0, CheckMarkKind.kept)], slots: 7);
    expect(
      find.descendant(
        of: find.byType(CalendarCheckStrip),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(CalendarCheckStrip),
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.byType(CalendarCheckStrip)).height,
      CheckMetrics.markHeight,
    );
  });

  test('repaints on what the strip draws from, and on nothing else', () {
    CalendarCheckStripPainter painter({
      List<CheckMark> marks = const [CheckMark(0, CheckMarkKind.kept)],
      int slots = 7,
      Color? primary,
      Color? onSurfaceVariant,
      Color? outline,
      Color? track,
      bool dimmed = false,
      double ratio = 3,
    }) => CalendarCheckStripPainter(
      marks: marks,
      slots: slots,
      primary: primary ?? scheme.primary,
      onSurfaceVariant: onSurfaceVariant ?? scheme.onSurfaceVariant,
      outline: outline ?? scheme.outline,
      track: track ?? scheme.rowDivider,
      dimmed: dimmed,
      devicePixelRatio: ratio,
    );
    final base = painter();
    expect(
      painter(
        marks: [const CheckMark(0, CheckMarkKind.kept)],
      ).shouldRepaint(base),
      isFalse,
      reason: 'an equal list in a new instance',
    );
    for (final (what, other) in [
      ('marks', painter(marks: const [CheckMark(1, CheckMarkKind.kept)])),
      ('slots', painter(slots: 31)),
      ('primary', painter(primary: scheme.secondary)),
      ('onSurfaceVariant', painter(onSurfaceVariant: scheme.secondary)),
      ('outline', painter(outline: scheme.secondary)),
      ('track', painter(track: scheme.secondary)),
      ('dimmed', painter(dimmed: true)),
      ('ratio', painter(ratio: 2.625)),
    ]) {
      expect(other.shouldRepaint(base), isTrue, reason: what);
    }
  });
}
