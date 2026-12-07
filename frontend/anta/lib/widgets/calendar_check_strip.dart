import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/form_metrics.dart';
import '../constants/report_metrics.dart';
import '../models/calendar_check_report.dart';
import '../utils/calendar_check_periods.dart';

/// What one slot of a check's strip shows (`docs/calendar-checks-specs/
/// pages.md` §2.6). A mark is told by its height and its outline, never by
/// hue alone (default D), so it survives a 3.7 dp tile and colour blindness.
enum CheckMarkKind {
  /// A period kept, or a running one already secured: a full tile.
  kept,

  /// A period missed, or a running one already lost: a stub on the tile's
  /// bottom edge.
  missed,

  /// The running period while still open: a heavy ring.
  running,

  /// A period left out: a bar across the tile's middle.
  leftOut,

  /// A period after today: a thin ring.
  future,

  /// One month of a year drawn as shares (form 3): the track filled from
  /// the bottom by the kept share.
  share,
}

/// One slot's mark. A slot with no mark — before the check began, past a
/// short month's length — is drawn blank.
final class CheckMark extends Equatable {
  /// [slot] counts from 0 at the strip's left.
  final int slot;
  final CheckMarkKind kind;

  /// A [CheckMarkKind.share]'s kept ÷ decided; 0 for every other kind.
  final double share;

  /// A share's month holds a decided period: with nothing kept it draws the
  /// missed stub on the track.
  final bool decided;

  /// A share's month holds today: the running ring is added over it.
  final bool running;

  const CheckMark(this.slot, this.kind)
    : share = 0,
      decided = false,
      running = false;

  const CheckMark.share(
    this.slot, {
    required this.share,
    required this.decided,
    this.running = false,
  }) : kind = CheckMarkKind.share;

  /// [summary]'s marks over [timeframe] on the Checks page: one per listed
  /// period at its slot ([CheckTimeframe.slotOf]) for form 2, one per month
  /// for form 3. [weekStart] places a day in a week; [today] is date-only
  /// UTC and places a week among those the timeframe lists.
  static List<CheckMark> listOf(
    CheckSummary summary,
    CheckTimeframe timeframe, {
    required DateTime today,
    required int weekStart,
  }) {
    if (summary.monthShares case final shares?) {
      return [
        for (final month in shares)
          if (month.afterToday)
            CheckMark(month.month - 1, CheckMarkKind.future)
          else if (!month.beforeStart)
            CheckMark.share(
              month.month - 1,
              share: month.share,
              decided: month.decided > 0,
              running: month.running,
            ),
      ];
    }
    final periods = CalendarCheckPeriods(
      summary.check.period,
      weekStart: weekStart,
    );
    return [
      for (final period in summary.periods)
        if (timeframe.slotOf(periods, period.start, today: today)
            case final slot when slot >= 0)
          CheckMark(slot, _kindOf(period)),
    ];
  }

  static CheckMarkKind _kindOf(CheckPeriodResult period) =>
      switch (period.state) {
        CheckPeriodState.kept => CheckMarkKind.kept,
        CheckPeriodState.missed => CheckMarkKind.missed,
        CheckPeriodState.excused => CheckMarkKind.leftOut,
        CheckPeriodState.future => CheckMarkKind.future,
        // Only the running period is open; a closed one is decided.
        CheckPeriodState.open =>
          period.running ? CheckMarkKind.running : CheckMarkKind.future,
      };

  @override
  List<Object?> get props => [slot, kind, share, decided, running];
}

/// A check's periods as one row of tiles — the Checks page's forms 2 and 3,
/// and a check's own page (§3.3) — [CheckMetrics.markHeight] tall at the
/// text column's width, repainting alone.
///
/// [slots] is fixed per scale (default C): a step from a 4-week month to a
/// 5-week one, or from February to March, never moves a mark under the
/// finger. Never spoken: the row or the strip row says what it shows.
class CalendarCheckStrip extends StatelessWidget {
  const CalendarCheckStrip({
    super.key,
    required this.marks,
    required this.slots,
    this.dimmed = false,
  });

  final List<CheckMark> marks;
  final int slots;

  /// A paused check (record AA): the kept and share fills at
  /// [FormMetrics.switchedOffTextAlpha], every other mark at full ink.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        height: CheckMetrics.markHeight,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: CalendarCheckStripPainter(
              marks: marks,
              slots: slots,
              primary: scheme.primary,
              onSurfaceVariant: scheme.onSurfaceVariant,
              outline: scheme.outline,
              track: scheme.rowDivider,
              dimmed: dimmed,
              devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// [CalendarCheckStrip]'s tiles, on `ReportYearStripPainter`'s grid: a
/// pitch of `(width + columnGap) / slots`, edges snapped to physical pixels
/// so every gap is the same number of them.
class CalendarCheckStripPainter extends CustomPainter {
  CalendarCheckStripPainter({
    required this.marks,
    required this.slots,
    required this.primary,
    required this.onSurfaceVariant,
    required this.outline,
    required this.track,
    required this.dimmed,
    required this.devicePixelRatio,
  });

  final List<CheckMark> marks;
  final int slots;
  final Color primary;
  final Color onSurfaceVariant;
  final Color outline;

  /// A share's empty part, the meter's track.
  final Color track;
  final bool dimmed;
  final double devicePixelRatio;

  /// [slot]'s tile in a strip of [slots] over [size]: from its pitch's start
  /// to the next one's less a whole gap of at least one physical pixel,
  /// every edge on a physical pixel. Public so a check's page lays its axis
  /// on the same tiles, and a suite can measure them.
  static Rect tileOf(
    int slot, {
    required int slots,
    required Size size,
    required double devicePixelRatio,
  }) {
    double snap(double logical) =>
        (logical * devicePixelRatio).roundToDouble() / devicePixelRatio;
    final pitch = (size.width + ReportMetrics.columnGap) / slots;
    final gap = math.max(1 / devicePixelRatio, snap(ReportMetrics.columnGap));
    return Rect.fromLTRB(
      snap(slot * pitch),
      0,
      snap((slot + 1) * pitch) - gap,
      snap(size.height),
    );
  }

  double _snap(double logical) =>
      (logical * devicePixelRatio).roundToDouble() / devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    if (slots <= 0) return;
    const radius = Radius.circular(ReportMetrics.whenCellRadius);
    final fill = dimmed
        ? primary.withValues(
            alpha: primary.a * FormMetrics.switchedOffTextAlpha,
          )
        : primary;
    for (final mark in marks) {
      if (mark.slot < 0 || mark.slot >= slots) continue;
      final rect = tileOf(
        mark.slot,
        slots: slots,
        size: size,
        devicePixelRatio: devicePixelRatio,
      );
      if (rect.width <= 0 || rect.height <= 0) continue;
      final tile = RRect.fromRectAndRadius(rect, radius);
      switch (mark.kind) {
        case CheckMarkKind.kept:
          canvas.drawRRect(tile, Paint()..color = fill);
        case CheckMarkKind.missed:
          _stub(canvas, rect, radius);
        case CheckMarkKind.leftOut:
          final thickness = math.max(
            1 / devicePixelRatio,
            _snap(CheckMetrics.excusedMarkThickness),
          );
          final top = _snap((rect.height - thickness) / 2);
          canvas.drawRect(
            Rect.fromLTRB(rect.left, top, rect.right, top + thickness),
            Paint()..color = outline,
          );
        case CheckMarkKind.future:
          _ring(canvas, tile, CheckMetrics.futureRingWidth, outline);
        case CheckMarkKind.running:
          _running(canvas, rect, tile);
        case CheckMarkKind.share:
          canvas.drawRRect(tile, Paint()..color = track);
          if (mark.share > 0) {
            final height = _snap(
              math.max(
                CheckMetrics.missedMarkHeight,
                mark.share.clamp(0.0, 1.0) * rect.height,
              ),
            );
            canvas
              ..save()
              ..clipRRect(tile)
              ..drawRect(
                Rect.fromLTRB(
                  rect.left,
                  rect.bottom - height,
                  rect.right,
                  rect.bottom,
                ),
                Paint()..color = fill,
              )
              ..restore();
          } else if (mark.decided) {
            _stub(canvas, rect, radius);
          }
          if (mark.running) _running(canvas, rect, tile);
      }
    }
  }

  /// The missed stub on [rect]'s bottom edge.
  void _stub(Canvas canvas, Rect rect, Radius radius) {
    final height = _snap(CheckMetrics.missedMarkHeight);
    canvas.drawRRect(
      RRect.fromLTRBR(
        rect.left,
        rect.bottom - height,
        rect.right,
        rect.bottom,
        radius,
      ),
      Paint()..color = onSurfaceVariant,
    );
  }

  /// A ring [width] wide, stroked inside [tile].
  void _ring(Canvas canvas, RRect tile, double width, Color color) {
    canvas.drawRRect(
      tile.deflate(width / 2),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  /// The running period: the heavy ring, or under a tile too narrow to hold
  /// it (31 days at 360) a thin ring and a tick in the axis gap below, which
  /// paints past the strip's box into the row's own air.
  void _running(Canvas canvas, Rect rect, RRect tile) {
    if (rect.width >= CheckMetrics.ringMinTileWidth) {
      _ring(canvas, tile, CheckMetrics.runningRingWidth, primary);
      return;
    }
    _ring(canvas, tile, CheckMetrics.futureRingWidth, primary);
    final top =
        rect.bottom +
        _snap(
          (ReportMetrics.yearAxisPadding - CheckMetrics.runningTickHeight) / 2,
        );
    canvas.drawRect(
      Rect.fromLTRB(
        rect.left,
        top,
        rect.right,
        top + _snap(CheckMetrics.runningTickHeight),
      ),
      Paint()..color = primary,
    );
  }

  @override
  bool shouldRepaint(CalendarCheckStripPainter oldDelegate) =>
      !listEquals(marks, oldDelegate.marks) ||
      slots != oldDelegate.slots ||
      primary != oldDelegate.primary ||
      onSurfaceVariant != oldDelegate.onSurfaceVariant ||
      outline != oldDelegate.outline ||
      track != oldDelegate.track ||
      dimmed != oldDelegate.dimmed ||
      devicePixelRatio != oldDelegate.devicePixelRatio;
}
