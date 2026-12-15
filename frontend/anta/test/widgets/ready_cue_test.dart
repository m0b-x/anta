import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/ready_cue_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/ready_cue.dart';

/// The one-time pulse on a button that has just become the way to finish:
/// silent on a first build that is already ready, once on the first flip
/// after the button's own change, never again, nothing under reduced motion,
/// and paint only — the child's box never moves. The halo is the scheme's
/// primary and hugs the button's visible shape. The date sheet's Save is one
/// of its two placements (the event form's Save is pinned in
/// `event_editor_redesign_test.dart`).
void main() {
  const childKey = Key('child');
  const half = Duration(milliseconds: 250);

  /// The middle of the beat, past the wait before it.
  final mid = ReadyCueMetrics.delay + half;

  /// A colour's hue as 8-bit channels: a paint keeps its colour in single
  /// precision, the scheme in double.
  int opaque(Color color) => color.withValues(alpha: 1).toARGB32();

  /// The halo as painted mid-beat, in the cue's own coordinates, and its
  /// paint's colour: the first rounded rect the cue draws, under the child.
  (RRect, Color) haloOf(WidgetTester tester, Finder cue) {
    late RRect rect;
    late Color color;
    expect(
      tester.renderObject(
        find.descendant(of: cue, matching: find.byType(CustomPaint)).first,
      ),
      paints..something((method, arguments) {
        if (method != #drawRRect) return false;
        rect = arguments[0] as RRect;
        color = (arguments[1] as Paint).color;
        return true;
      }),
    );
    return (rect, color);
  }

  /// The gaps between the halo and the child's visible shape — the
  /// button's ink, scaled as drawn — left, top, right and bottom.
  List<double> gapsOf(WidgetTester tester, Finder cue, Finder ink) {
    final halo = haloOf(tester, cue).$1.outerRect.shift(tester.getTopLeft(cue));
    final shape = tester.getRect(ink);
    return [
      shape.left - halo.left,
      shape.top - halo.top,
      halo.right - shape.right,
      halo.bottom - shape.bottom,
    ];
  }

  double scaleOf(WidgetTester tester, [Finder? cue]) => tester
      .widget<Transform>(
        find
            .descendant(
              of: cue ?? find.byType(ReadyCue),
              matching: find.byType(Transform),
            )
            .first,
      )
      .transform
      .getMaxScaleOnAxis();

  Widget host({required bool ready, bool disableAnimations = false}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: Center(
            child: ReadyCue(
              ready: ready,
              child: FilledButton(
                key: childKey,
                onPressed: () {},
                child: const Text('Save'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('silent on a first build that is already ready', (tester) async {
    await tester.pumpWidget(host(ready: true));
    await tester.pump(mid);
    expect(scaleOf(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a State that opened ready stays silent when it goes false '
      'and back', (tester) async {
    await tester.pumpWidget(host(ready: true));
    await tester.pumpWidget(host(ready: false));
    await tester.pumpWidget(host(ready: true));
    await tester.pump(mid);
    expect(scaleOf(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('plays once on the first flip, the child box unmoved, and '
      'never again', (tester) async {
    await tester.pumpWidget(host(ready: false));
    final size = tester.getSize(find.byKey(childKey));
    final box = tester.getRect(find.byType(ReadyCue));

    await tester.pumpWidget(host(ready: true));
    await tester.pump(mid);
    expect(scaleOf(tester), greaterThan(1));
    expect(scaleOf(tester), lessThanOrEqualTo(ReadyCueMetrics.peakScale));
    expect(tester.getSize(find.byKey(childKey)), size);
    expect(tester.getRect(find.byType(ReadyCue)), box);

    await tester.pumpAndSettle();
    expect(scaleOf(tester), 1);
    expect(tester.getSize(find.byKey(childKey)), size);
    expect(tester.getRect(find.byType(ReadyCue)), box);

    await tester.pumpWidget(host(ready: false));
    await tester.pumpWidget(host(ready: true));
    await tester.pump(mid);
    expect(scaleOf(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('nothing plays under reduced motion', (tester) async {
    await tester.pumpWidget(host(ready: false, disableAnimations: true));
    await tester.pumpWidget(host(ready: true, disableAnimations: true));
    await tester.pump(mid);
    expect(scaleOf(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the beat waits for the button to finish enabling, and a '
      'State disposed during the wait leaves nothing pending', (tester) async {
    await tester.pumpWidget(host(ready: false));
    await tester.pumpWidget(host(ready: true));
    await tester.pump(ReadyCueMetrics.delay - const Duration(milliseconds: 1));
    expect(scaleOf(tester), 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(mid);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the halo is the primary, hugs the visible shape with one gap '
      'on all four sides, and grows at full strength before it fades', (
    tester,
  ) async {
    final cue = find.byType(ReadyCue);
    final ink = find.descendant(
      of: find.byKey(childKey),
      matching: find.byType(Material),
    );
    await tester.pumpWidget(host(ready: false));
    expect(tester.getSize(cue).height, ReadyCueMetrics.tapTargetHeight);
    expect(tester.getSize(ink).height, ReadyCueMetrics.buttonHeight);
    final primary = Theme.of(tester.element(cue)).colorScheme.primary;

    await tester.pumpWidget(host(ready: true));
    await tester.pump(ReadyCueMetrics.delay + const Duration(milliseconds: 50));
    final (early, earlyColor) = haloOf(tester, cue);
    expect(
      earlyColor.a,
      moreOrLessEquals(primary.a * ReadyCueMetrics.haloAlpha, epsilon: 1e-6),
    );

    await tester.pump(const Duration(milliseconds: 200));
    final (later, laterColor) = haloOf(tester, cue);
    expect(later.outerRect.height, greaterThan(early.outerRect.height));
    expect(laterColor.a, greaterThan(0));
    expect(laterColor.a, lessThan(earlyColor.a));
    expect(opaque(laterColor), opaque(primary));
    final gaps = gapsOf(tester, cue, ink);
    expect(gaps.first, greaterThan(0));
    for (final gap in gaps) {
      expect(gap, moreOrLessEquals(gaps.first, epsilon: 0.01));
    }
    await tester.pumpAndSettle();
  });

  testWidgets('adds nothing to semantics and takes no tap from the child', (
    tester,
  ) async {
    var taps = 0;
    Widget build(bool ready) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: ReadyCue(
            ready: ready,
            child: FilledButton(
              onPressed: () => taps++,
              child: const Text('Save'),
            ),
          ),
        ),
      ),
    );
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(build(false));
    final before = tester.getSemantics(find.text('Save'));
    await tester.pumpWidget(build(true));
    await tester.pump(mid);
    expect(tester.getSemantics(find.text('Save')).id, before.id);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    handle.dispose();
  });

  group("the date sheet's Save", () {
    DateTime d(int year, int month, int day) => DateTime.utc(year, month, day);
    Finder gridDay(DateTime day) => find.byWidgetPredicate(
      (w) => w is CalendarDayCell && w.day == day && !w.isOutside,
    );
    Finder saveCue() => find.ancestor(
      of: find.bySemanticsIdentifier(SemanticsIds.datePickerSave),
      matching: find.byType(ReadyCue),
    );

    Future<void> openMulti(
      WidgetTester tester, {
      bool allowEmpty = false,
    }) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(412, 915);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => CalendarDatePickerSheet.pickMulti(
                  context,
                  initialSelection: {d(2026, 9, 25)},
                  firstDate: CalendarBounds.earliest,
                  lastDate: CalendarBounds.latest,
                  appearance: const CalendarAppearance(),
                  allowEmpty: allowEmpty,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('where an empty set is allowed, Clear on a set plays it', (
      tester,
    ) async {
      await openMulti(tester, allowEmpty: true);
      expect(scaleOf(tester, saveCue()), 1);

      await tester.tap(find.text('Clear'));
      await tester.pump();
      await tester.pump(mid);
      expect(scaleOf(tester, saveCue()), greaterThan(1));
      await tester.pumpAndSettle();
    });

    testWidgets('waits for the first pick, plays on it, and not on the next', (
      tester,
    ) async {
      await openMulti(tester);
      expect(scaleOf(tester, saveCue()), 1);

      await tester.tap(gridDay(d(2026, 9, 28)));
      await tester.pump();
      await tester.pump(mid);
      final scale = scaleOf(tester, saveCue());
      expect(scale, greaterThan(1));
      // The halo is the primary and a 40 dp pill around the label inside
      // the text button's 48 dp box, as far off it above as at the sides.
      final primary = Theme.of(tester.element(saveCue())).colorScheme.primary;
      final (halo, color) = haloOf(tester, saveCue());
      expect(opaque(color), opaque(primary));
      final box = Offset.zero & tester.getSize(saveCue());
      expect(box.height, ReadyCueMetrics.tapTargetHeight);
      final shape = Rect.fromCenter(
        center: box.center,
        width: box.width * scale,
        height: ReadyCueMetrics.buttonHeight * scale,
      );
      expect(halo.outerRect.center.dx, moreOrLessEquals(shape.center.dx));
      expect(halo.outerRect.center.dy, moreOrLessEquals(shape.center.dy));
      expect(
        halo.outerRect.width - shape.width,
        moreOrLessEquals(halo.outerRect.height - shape.height),
      );
      // Nothing between the cue and the sheet clips its halo.
      final sheet = tester.renderObject(find.byType(CalendarDatePickerSheet));
      RenderObject? node = tester.renderObject(saveCue()).parent;
      while (node != null && node != sheet) {
        expect(
          node,
          isNot(
            anyOf(
              isA<RenderClipRect>(),
              isA<RenderClipRRect>(),
              isA<RenderClipPath>(),
              isA<RenderClipOval>(),
            ),
          ),
        );
        node = node.parent;
      }
      await tester.pumpAndSettle();
      expect(scaleOf(tester, saveCue()), 1);

      await tester.tap(gridDay(d(2026, 9, 29)));
      await tester.pump();
      await tester.pump(mid);
      expect(scaleOf(tester, saveCue()), 1);
    });

    testWidgets('in Several dates it waits for a change from the carried day', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(412, 915);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => CalendarDatePickerSheet.pickOneOrSeveral(
                  context,
                  initialDate: d(2026, 9, 25),
                  firstDate: CalendarBounds.earliest,
                  lastDate: CalendarBounds.latest,
                  appearance: const CalendarAppearance(),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.datePickerCount('several')),
      );
      await tester.pump();
      await tester.pump(mid);
      expect(scaleOf(tester, saveCue()), 1);

      await tester.tap(gridDay(d(2026, 9, 28)));
      await tester.pump();
      await tester.pump(mid);
      expect(scaleOf(tester, saveCue()), greaterThan(1));
      await tester.pumpAndSettle();
    });
  });
}
