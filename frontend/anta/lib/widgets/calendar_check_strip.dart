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
/// On a paused check's strip the kinds drawn in `primary` or
/// `onSurfaceVariant` — kept, missed, running, a share's fill — take one dim
/// together; the outline's kinds and the track keep their ink (BN).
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
/// short month's length — is drawn blank; a strip with no mark at all is a
/// row of track tiles (BD 2).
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
          if (month.afterEnd)
            ...const <CheckMark>[]
          else if (month.afterToday)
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
    // A custom length's marks sit on its own periods, not its unit's.
    final periods = CalendarCheckPeriods.of(
      summary.check,
      weekStart: weekStart,
    );
    final slots = timeframe.slotsFor(periods, [
      for (final period in summary.periods) period.start,
    ], today: today);
    return [
      for (var i = 0; i < summary.periods.length; i++)
        if (slots[i] >= 0) CheckMark(slots[i], _kindOf(summary.periods[i])),
    ];
  }

  /// The mark one judged [period] wears — a check's page lays a year of
  /// them on its own slots.
  static CheckMarkKind kindOf(CheckPeriodResult period) => _kindOf(period);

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

  /// A paused check (record AA, BN): the kept and share fills, the running
  /// ring and its tick, and the missed stub at
  /// [FormMetrics.switchedOffTextAlpha]; the track, the left-out bar and the
  /// thin rings of periods to come keep their ink, since a pause does not
  /// move what is still ahead.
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

  /// The slot whose tile is nearest to [dx] in the strip [tileOf] lays out: a
  /// gap is shared by the two tiles beside it, and what lies past an end is
  /// the end's.
  static int slotAt(
    double dx, {
    required int slots,
    required Size size,
    required double devicePixelRatio,
  }) {
    double away(int slot) {
      final tile = tileOf(
        slot,
        slots: slots,
        size: size,
        devicePixelRatio: devicePixelRatio,
      );
      return math.max(tile.left - dx, dx - tile.right);
    }

    final pitch = (size.width + ReportMetrics.columnGap) / slots;
    final slot = (dx / pitch).floor().clamp(0, slots - 1);
    final next = math.min(slot + 1, slots - 1);
    return away(next) < away(slot) ? next : slot;
  }

  /// Whether the running mark is the heavy ring at [width] (BD 3): decided
  /// once per strip from the tile's width before it is snapped, since the
  /// snapped width of a 31-day month's tiles falls on either side of
  /// [CheckMetrics.ringMinTileWidth] from one slot to the next — every day
  /// of a month must wear the same "now". Public so a suite can name the
  /// widths on either side.
  static bool wearsHeavyRing({required int slots, required double width}) =>
      (width + ReportMetrics.columnGap) / slots - ReportMetrics.columnGap >=
      CheckMetrics.ringMinTileWidth;

  double _snap(double logical) =>
      (logical * devicePixelRatio).roundToDouble() / devicePixelRatio;

  /// [logical] rounded up to a whole physical pixel: an inset that must
  /// clear a ring by at least its width. The small allowance keeps a width
  /// already on a pixel (3 dp at 3.0) from rounding up a pixel more.
  double _snapUp(double logical) =>
      (logical * devicePixelRatio - _pixelSlack).ceilToDouble() /
      devicePixelRatio;

  static const double _pixelSlack = 1e-6;

  /// [color] as a paused strip wears it: every mark a period earned takes
  /// the same dim, so the strip reads as one state (BN).
  Color _inked(Color color) => dimmed
      ? color.withValues(alpha: color.a * FormMetrics.switchedOffTextAlpha)
      : color;

  // One paint per role for the painter's life, never one per mark.
  late final Paint _fillPaint = Paint()..color = _inked(primary);
  late final Paint _primaryPaint = Paint()..color = _inked(primary);
  late final Paint _stubPaint = Paint()..color = _inked(onSurfaceVariant);
  late final Paint _outlinePaint = Paint()..color = outline;
  late final Paint _trackPaint = Paint()..color = track;
  late final Paint _futureRingPaint = _stroke(
    outline,
    CheckMetrics.futureRingWidth,
  );
  late final Paint _runningRingPaint = _stroke(
    _inked(primary),
    CheckMetrics.runningRingWidth,
  );
  late final Paint _thinRunningRingPaint = _stroke(
    _inked(primary),
    CheckMetrics.futureRingWidth,
  );

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  @override
  void paint(Canvas canvas, Size size) {
    if (slots <= 0) return;
    const radius = Radius.circular(ReportMetrics.whenCellRadius);
    Rect tileAt(int slot) => tileOf(
      slot,
      slots: slots,
      size: size,
      devicePixelRatio: devicePixelRatio,
    );
    // Nothing to judge (BD 2): a row of track tiles, the strip's own word
    // for it, rather than a blank band that reads as a hole in the row.
    if (marks.isEmpty) {
      for (var slot = 0; slot < slots; slot++) {
        final rect = tileAt(slot);
        if (rect.width <= 0 || rect.height <= 0) continue;
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), _trackPaint);
      }
      return;
    }
    final heavy = wearsHeavyRing(slots: slots, width: size.width);
    for (final mark in marks) {
      if (mark.slot < 0 || mark.slot >= slots) continue;
      final rect = tileAt(mark.slot);
      if (rect.width <= 0 || rect.height <= 0) continue;
      final tile = RRect.fromRectAndRadius(rect, radius);
      switch (mark.kind) {
        case CheckMarkKind.kept:
          canvas.drawRRect(tile, _fillPaint);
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
            _outlinePaint,
          );
        case CheckMarkKind.future:
          _ring(canvas, tile, CheckMetrics.futureRingWidth, _futureRingPaint);
        case CheckMarkKind.running:
          _running(canvas, rect, tile, heavy: heavy);
        case CheckMarkKind.share:
          _share(canvas, mark, rect, tile, heavy: heavy);
      }
    }
  }

  /// A month share: the track filled from the bottom by the kept share, or
  /// the missed stub on it. The running month's share draws inside its ring
  /// by the ring's width and [CheckMetrics.runningKeylineWidth] (BD 1), so
  /// the ring stands clear of a share that is full.
  void _share(
    Canvas canvas,
    CheckMark mark,
    Rect rect,
    RRect tile, {
    required bool heavy,
  }) {
    final inset = mark.running
        ? _snapUp(
            (heavy
                    ? CheckMetrics.runningRingWidth
                    : CheckMetrics.futureRingWidth) +
                CheckMetrics.runningKeylineWidth,
          )
        : 0.0;
    final inner = rect.deflate(inset);
    if (inner.width > 0 && inner.height > 0) {
      final track = tile.deflate(inset);
      canvas.drawRRect(track, _trackPaint);
      if (mark.share > 0) {
        final height = math.min(
          inner.height,
          _snap(
            math.max(
              CheckMetrics.missedMarkHeight,
              mark.share.clamp(0.0, 1.0) * inner.height,
            ),
          ),
        );
        canvas
          ..save()
          ..clipRRect(track)
          ..drawRect(
            Rect.fromLTRB(
              inner.left,
              inner.bottom - height,
              inner.right,
              inner.bottom,
            ),
            _fillPaint,
          )
          ..restore();
      } else if (mark.decided) {
        _stub(canvas, inner, track.tlRadius);
      }
    }
    if (mark.running) _running(canvas, rect, tile, heavy: heavy);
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
      _stubPaint,
    );
  }

  /// A ring [width] wide, stroked inside [tile] with [paint].
  void _ring(Canvas canvas, RRect tile, double width, Paint paint) {
    canvas.drawRRect(tile.deflate(width / 2), paint);
  }

  /// The running period: the [heavy] ring, or on a strip whose tiles are
  /// too narrow to hold it (31 days at 360) a thin ring and a tick in the
  /// axis gap below, which paints past the strip's box into the row's own
  /// air.
  void _running(Canvas canvas, Rect rect, RRect tile, {required bool heavy}) {
    if (heavy) {
      _ring(canvas, tile, CheckMetrics.runningRingWidth, _runningRingPaint);
      return;
    }
    _ring(canvas, tile, CheckMetrics.futureRingWidth, _thinRunningRingPaint);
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
      _primaryPaint,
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
