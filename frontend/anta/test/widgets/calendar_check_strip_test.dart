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

  CalendarCheckStripPainter stripPainter({
    required List<CheckMark> marks,
    int slots = 7,
    double ratio = 3,
    bool dimmed = false,
  }) => CalendarCheckStripPainter(
    marks: marks,
    slots: slots,
    primary: scheme.primary,
    onSurfaceVariant: scheme.onSurfaceVariant,
    outline: scheme.outline,
    track: scheme.rowDivider,
    dimmed: dimmed,
    devicePixelRatio: ratio,
  );

  /// The rects and rounded rects [painter] draws on a strip [width] wide,
  /// in order, each with its paint.
  List<({Object shape, Paint paint})> drawn(
    CalendarCheckStripPainter painter, {
    double width = column,
  }) {
    final canvas = TestRecordingCanvas();
    painter.paint(canvas, Size(width, CheckMetrics.markHeight));
    return [
      for (final call in canvas.invocations)
        if (call.invocation.memberName == #drawRect ||
            call.invocation.memberName == #drawRRect)
          (
            shape: call.invocation.positionalArguments[0] as Object,
            paint: call.invocation.positionalArguments[1] as Paint,
          ),
    ];
  }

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

    testWidgets('a strip with no mark is a row of track tiles on tileOf\'s '
        'rects, never dimmed (BD 2)', (tester) async {
      for (final slots in [7, CheckMetrics.monthDaySlots]) {
        await pump(tester, const [], slots: slots, dimmed: true);
        var expected = paints;
        for (var slot = 0; slot < slots; slot++) {
          expected = expected
            ..rrect(
              rrect: rounded(tile(slot, slots)),
              color: scheme.rowDivider,
            );
        }
        expect(painted(), expected, reason: '$slots slots');
        expect(
          drawn(stripPainter(marks: const [], slots: slots)),
          hasLength(slots),
        );
      }
    });

    test('a strip with a mark draws its blank slots blank: no track tile', () {
      final calls = drawn(
        stripPainter(marks: const [CheckMark(2, CheckMarkKind.kept)]),
      );
      expect(calls, hasLength(1));
      expect(calls.single.paint.color.toARGB32(), scheme.primary.toARGB32());
    });

    group('the running mark is the same on every day of a month (BD 3)', () {
      for (final (width, heavy) in [(column, false), (352.0, true)]) {
        for (final ratio in [1.0, 2.0, 2.625, 3.0]) {
          test('31 slots, $width dp at $ratio: '
              '${heavy ? 'the heavy ring' : 'the thin ring and the tick'}', () {
            expect(
              CalendarCheckStripPainter.wearsHeavyRing(
                slots: CheckMetrics.monthDaySlots,
                width: width,
              ),
              heavy,
            );
            for (var slot = 0; slot < CheckMetrics.monthDaySlots; slot++) {
              final calls = drawn(
                stripPainter(
                  marks: [CheckMark(slot, CheckMarkKind.running)],
                  slots: CheckMetrics.monthDaySlots,
                  ratio: ratio,
                ),
                width: width,
              );
              final ring = calls.first;
              expect(ring.paint.style, PaintingStyle.stroke, reason: '$slot');
              expect(
                ring.paint.strokeWidth,
                heavy
                    ? CheckMetrics.runningRingWidth
                    : CheckMetrics.futureRingWidth,
                reason: 'slot $slot',
              );
              expect(
                calls.length,
                heavy ? 1 : 2,
                reason: 'slot $slot: the tick goes with the thin ring',
              );
            }
          });
        }
      }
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

    testWidgets('decided with none kept: the missed stub on the track', (
      tester,
    ) async {
      await pump(tester, const [
        CheckMark.share(11, share: 0, decided: true),
      ], slots: 12);
      final rect = tile(11, 12);
      expect(
        painted(),
        paints
          ..rrect(rrect: rounded(rect), color: scheme.rowDivider)
          ..rrect(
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
      expect(painted(), isNot(paints..rect(color: scheme.primary)));
    });

    group('the running month\'s share stands inside its ring (BD 1)', () {
      const keyline =
          CheckMetrics.runningRingWidth + CheckMetrics.runningKeylineWidth;
      void expectInside(Rect inner, Rect rect, double ratio, String what) {
        expect(inner.left, greaterThanOrEqualTo(rect.left + keyline - 1e-9));
        expect(inner.top, greaterThanOrEqualTo(rect.top + keyline - 1e-9));
        expect(inner.right, lessThanOrEqualTo(rect.right - keyline + 1e-9));
        expect(
          inner.bottom,
          lessThanOrEqualTo(rect.bottom - keyline + 1e-9),
          reason: what,
        );
        for (final edge in [inner.left, inner.top, inner.right, inner.bottom]) {
          expect(
            (edge * ratio - (edge * ratio).roundToDouble()).abs(),
            lessThan(1e-6),
            reason: '$what: $edge on a physical pixel at $ratio',
          );
        }
      }

      for (final ratio in [1.0, 2.0, 2.625, 3.0]) {
        test('at $ratio: a full share\'s track and fill, and a decided '
            'month\'s stub', () {
          final rect = tile(4, 12, ratio: ratio);
          final full = drawn(
            stripPainter(
              marks: const [
                CheckMark.share(4, share: 1, decided: true, running: true),
              ],
              slots: 12,
              ratio: ratio,
            ),
          );
          final track = full.firstWhere(
            (c) => c.paint.color.toARGB32() == scheme.rowDivider.toARGB32(),
          );
          expectInside((track.shape as RRect).outerRect, rect, ratio, 'track');
          final fill = full.firstWhere(
            (c) =>
                c.shape is Rect &&
                c.paint.color.toARGB32() == scheme.primary.toARGB32(),
          );
          expectInside(fill.shape as Rect, rect, ratio, 'fill');
          expect(
            (fill.shape as Rect).height,
            closeTo((track.shape as RRect).outerRect.height, 1e-9),
            reason: 'a full share fills the inset track, never more',
          );
          final ring = full.last;
          expect(ring.paint.style, PaintingStyle.stroke);
          expect(ring.paint.strokeWidth, CheckMetrics.runningRingWidth);

          final none = drawn(
            stripPainter(
              marks: const [
                CheckMark.share(4, share: 0, decided: true, running: true),
              ],
              slots: 12,
              ratio: ratio,
            ),
          );
          final stub = none.firstWhere(
            (c) =>
                c.paint.color.toARGB32() == scheme.onSurfaceVariant.toARGB32(),
          );
          expectInside((stub.shape as RRect).outerRect, rect, ratio, 'stub');
          expect(
            none.where(
              (c) =>
                  c.shape is Rect &&
                  c.paint.color.toARGB32() == scheme.primary.toARGB32(),
            ),
            isEmpty,
          );
        });
      }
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
      'alpha', (tester) async {
    await pump(
      tester,
      const [
        CheckMark(0, CheckMarkKind.kept),
        CheckMark(1, CheckMarkKind.missed),
      ],
      slots: 7,
      dimmed: true,
    );
    Color faded(Color color) =>
        color.withValues(alpha: color.a * FormMetrics.switchedOffTextAlpha);
    expect(
      painted(),
      paints
        ..rrect(rrect: rounded(tile(0, 7)), color: faded(scheme.primary))
        ..rrect(color: faded(scheme.onSurfaceVariant)),
    );
  });

  group('paused dims every mark a period earned (BN)', () {
    // Compared as the paint holds them: 32-bit ARGB.
    int faded(Color color) => color
        .withValues(alpha: color.a * FormMetrics.switchedOffTextAlpha)
        .toARGB32();
    final earned = {
      scheme.primary.toARGB32(),
      scheme.onSurfaceVariant.toARGB32(),
    };
    final kept = {scheme.outline.toARGB32(), scheme.rowDivider.toARGB32()};

    // Every kind on a week; the shares, a missed month and the running
    // month on a year; the thin ring and its tick on a 31-day month.
    final strips = <(String, List<CheckMark>, int)>[
      (
        'a week of every kind',
        const [
          CheckMark(0, CheckMarkKind.kept),
          CheckMark(1, CheckMarkKind.missed),
          CheckMark(2, CheckMarkKind.leftOut),
          CheckMark(3, CheckMarkKind.running),
          CheckMark(4, CheckMarkKind.future),
        ],
        7,
      ),
      (
        'a year of shares',
        const [
          CheckMark.share(0, share: 0.5, decided: true),
          CheckMark.share(1, share: 0, decided: true),
          CheckMark.share(2, share: 0.25, decided: true, running: true),
          CheckMark(3, CheckMarkKind.future),
        ],
        12,
      ),
      (
        'a month of narrow tiles',
        const [
          CheckMark(0, CheckMarkKind.kept),
          CheckMark(1, CheckMarkKind.missed),
          CheckMark(2, CheckMarkKind.running),
          CheckMark(3, CheckMarkKind.future),
        ],
        31,
      ),
    ];

    for (final (name, marks, slots) in strips) {
      test('$name: the same shapes; primary and onSurfaceVariant dimmed, '
          'the outline and the track at full ink', () {
        final live = drawn(stripPainter(marks: marks, slots: slots));
        final paused = drawn(
          stripPainter(marks: marks, slots: slots, dimmed: true),
        );
        expect(paused, hasLength(live.length));
        for (var i = 0; i < live.length; i++) {
          final color = live[i].paint.color.toARGB32();
          expect(paused[i].shape, live[i].shape, reason: '$i');
          expect(paused[i].paint.style, live[i].paint.style, reason: '$i');
          expect(
            paused[i].paint.strokeWidth,
            live[i].paint.strokeWidth,
            reason: '$i',
          );
          expect(
            paused[i].paint.color.toARGB32(),
            earned.contains(color) ? faded(Color(color)) : color,
            reason: '$i: ${color.toRadixString(16)}',
          );
          expect(earned.union(kept), contains(color), reason: '$i');
        }
      });
    }

    test('every role is drawn: fills, the stub, both running rings and the '
        'tick, the bar, the rings to come, the track', () {
      expect(
        CalendarCheckStripPainter.wearsHeavyRing(slots: 31, width: column),
        isFalse,
      );
      expect(
        CalendarCheckStripPainter.wearsHeavyRing(slots: 7, width: column),
        isTrue,
      );
      final calls = [
        for (final (_, marks, slots) in strips)
          ...drawn(stripPainter(marks: marks, slots: slots, dimmed: true)),
      ];
      bool any(int color, PaintingStyle style, [double? width]) => calls.any(
        (call) =>
            call.paint.color.toARGB32() == color &&
            call.paint.style == style &&
            (width == null || call.paint.strokeWidth == width),
      );
      final primary = faded(scheme.primary);
      expect(any(primary, PaintingStyle.fill), isTrue, reason: 'fill, tick');
      expect(
        any(primary, PaintingStyle.stroke, CheckMetrics.runningRingWidth),
        isTrue,
        reason: 'the heavy running ring',
      );
      expect(
        any(primary, PaintingStyle.stroke, CheckMetrics.futureRingWidth),
        isTrue,
        reason: 'the thin running ring',
      );
      expect(
        any(faded(scheme.onSurfaceVariant), PaintingStyle.fill),
        isTrue,
        reason: 'the missed stub',
      );
      final outline = scheme.outline.toARGB32();
      expect(any(outline, PaintingStyle.fill), isTrue, reason: 'the bar');
      expect(
        any(outline, PaintingStyle.stroke),
        isTrue,
        reason: 'a ring to come',
      );
      expect(any(scheme.rowDivider.toARGB32(), PaintingStyle.fill), isTrue);
    });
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
