import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderCustomPaint, RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/report_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/form_rows.dart' show FormChevron;
import 'package:anta/widgets/report_detail_cues.dart'
    show reportChartCaptionLine;
import 'package:anta/widgets/report_when_chart.dart';

import '../goldens/support/golden_fonts.dart';

/// The When card (S5 §2.3): the grid's geometry from the painter's own
/// calls, the weekday and hour labels per text scale and clock, the ramp's
/// tokens and contrast, the caption and the one spoken node — with Roboto
/// loaded, as the spec measured.
void main() {
  setUpAll(loadGoldenFonts);

  // 34 timed days on a Monday start; the peak cell Tuesday 18:00, one cell
  // per ramp step and the rest empty.
  int at(int row, int hour) => row * ReportWhen.hoursPerDay + hour;
  final peakWhen = ReportWhen(
    cells: [
      for (var i = 0; i < ReportWhen.cellCount; i++)
        switch (i) {
          _ when i == at(1, 18) => 600, // step 4, the peak
          _ when i == at(0, 18) => 500, // step 4
          _ when i == at(1, 19) => 450, // step 3
          _ when i == at(3, 7) => 300, // step 2
          _ when i == at(5, 10) => 60, // step 1
          _ => 0,
        },
    ],
    timedDays: 34,
    busiestWeekday: 1,
    busiestHour: 18,
  );
  final quietWhen = ReportWhen(cells: peakWhen.cells, timedDays: 9);

  Future<void> pump(
    WidgetTester tester,
    ReportWhen when, {
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Brightness brightness = Brightness.light,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
    double width = 360,
    bool use24Hour = true,
    VoidCallback? onTap,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = Size(width, 780);
    await tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.light
            ? AppTheme.light()
            : AppTheme.dark(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            alwaysUse24HourFormat: use24Hour,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            // The page's group inset, so the card is the page's width.
            padding: const EdgeInsets.symmetric(
              horizontal: RowMetrics.groupInset,
            ),
            children: [
              Builder(
                builder: (context) => ReportWhenChart(
                  when: when,
                  labels: ReportLabels(AppLocalizations.of(context)!),
                  weekStart: weekStart,
                  onTap: onTap,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  }

  Finder card() => find.byType(ReportWhenChart);

  /// The grid's own paint.
  Finder plot() => find.descendant(
    of: card(),
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter != null,
    ),
  );

  /// The cells' calls from the painter itself, row-major.
  List<(RRect, Color)> cells(WidgetTester tester) {
    final render = tester.renderObject<RenderCustomPaint>(plot());
    final canvas = TestRecordingCanvas();
    render.painter!.paint(canvas, render.size);
    return [
      for (final call in canvas.invocations)
        if (call.invocation.memberName == #drawRRect)
          (
            call.invocation.positionalArguments[0] as RRect,
            (call.invocation.positionalArguments[1] as Paint).color,
          ),
    ];
  }

  /// The card's texts with their boxes, top to bottom then left to right.
  List<(String, Rect)> texts(WidgetTester tester) {
    final found = [
      for (final element
          in find
              .descendant(of: card(), matching: find.byType(Text))
              .evaluate())
        (
          (element.widget as Text).data!,
          tester.getRect(find.byWidget(element.widget)),
        ),
    ];
    found.sort(
      (a, b) => a.$2.top != b.$2.top
          ? a.$2.top.compareTo(b.$2.top)
          : a.$2.left.compareTo(b.$2.left),
    );
    return found;
  }

  const weekdays = {'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'};

  /// The weekday labels, top to bottom.
  List<String> weekdayLabels(WidgetTester tester) => [
    for (final (text, _) in texts(tester))
      if (weekdays.contains(text)) text,
  ];

  /// The hour labels with their boxes, left to right: the texts below the
  /// grid's last line.
  List<(String, Rect)> hourAxis(WidgetTester tester) {
    final grid = cells(tester);
    final plotTop = tester.getRect(plot()).top;
    final gridBottom = plotTop + grid.last.$1.bottom;
    return [
      for (final (text, rect) in texts(tester))
        if (rect.top > gridBottom && !text.contains('Busiest')) (text, rect),
    ]..sort((a, b) => a.$2.left.compareTo(b.$2.left));
  }

  /// The hour labels, left to right.
  List<String> hourLabels(WidgetTester tester) => [
    for (final (text, _) in hourAxis(tester)) text,
  ];

  /// The grid's left edge on screen: where the first hour's pitch starts,
  /// to within the half pixel the painter's snapped cell edge moves it.
  double gridLeft(WidgetTester tester) =>
      tester.getRect(plot()).left +
      cells(tester).first.$1.left -
      ReportMetrics.columnGap / 2 -
      0.5;

  group('geometry', () {
    testWidgets('360 en 1.0: the spec\'s grid, every weekday, step 3', (
      tester,
    ) async {
      await pump(tester, peakWhen);
      expect(tester.getSize(card()).height, closeTo(202, 1));
      final grid = cells(tester);
      expect(grid, hasLength(ReportWhen.cellCount));
      final first = grid.first.$1;
      final labelColumn = first.left - ReportMetrics.columnGap / 2;
      expect(labelColumn, closeTo(34.7, 1));
      final pitch = (grid[23].$1.left - first.left) / 23;
      expect(pitch, closeTo(10.89, 0.05));
      for (final (cell, _) in grid) {
        expect(cell.width, closeTo(8.89, 1));
        expect(cell.height, closeTo(16, 1));
        expect(cell.tlRadiusX, ReportMetrics.whenCellRadius);
      }
      expect(grid[ReportWhen.hoursPerDay].$1.top - first.top, closeTo(18, 1));
      expect(weekdayLabels(tester), [
        'Mon',
        'Tue',
        'Wed',
        'Thu',
        'Fri',
        'Sat',
        'Sun',
      ]);
      expect(hourLabels(tester), [
        for (var hour = 0; hour < 24; hour += 3) '$hour',
      ]);
    });

    testWidgets('a weekday label is centred on its row\'s cells', (
      tester,
    ) async {
      await pump(tester, peakWhen);
      final grid = cells(tester);
      final plotTop = tester.getRect(plot()).top;
      final tue = tester.getRect(find.text('Tue'));
      final cell = grid[ReportWhen.hoursPerDay].$1;
      expect(tue.center.dy, closeTo(plotTop + cell.center.dy, 0.5));
    });

    testWidgets('360 en 1.3: every other weekday, step 3', (tester) async {
      await pump(tester, peakWhen, textScale: 1.3);
      // Sunday's label ends about 1 dp past the grid, inside the axis gap.
      expect(tester.getSize(card()).height, closeTo(234.3, 1));
      expect(weekdayLabels(tester), ['Mon', 'Wed', 'Fri', 'Sun']);
      expect(hourLabels(tester), hasLength(8));
    });

    testWidgets('360 en 2.0: the 2:1 cap, step 6, the caption on two lines', (
      tester,
    ) async {
      await pump(tester, peakWhen, textScale: 2.0);
      // Sunday's label ends about 8 dp past the grid, past the axis gap;
      // the axis starts flush under it.
      expect(tester.getSize(card()).height, closeTo(289.5, 1));
      final grid = cells(tester);
      expect(
        grid[ReportWhen.hoursPerDay].$1.top - grid.first.$1.top,
        closeTo(19.61, 1),
      );
      expect(weekdayLabels(tester), ['Mon', 'Wed', 'Fri', 'Sun']);
      expect(hourLabels(tester), ['0', '6', '12', '18']);
    });

    testWidgets('360 en 2.0: no weekday label reaches into the hour axis', (
      tester,
    ) async {
      await pump(tester, peakWhen, textScale: 2.0);
      final axis = hourAxis(tester);
      expect(axis, isNotEmpty);
      final axisTop = axis.map((label) => label.$2.top).reduce(math.min);
      for (final (text, rect) in texts(tester)) {
        if (!weekdays.contains(text)) continue;
        expect(rect.bottom, lessThanOrEqualTo(axisTop + 0.01), reason: text);
      }
    });

    testWidgets('412 en 1.0: a wider pitch, the same card', (tester) async {
      await pump(tester, peakWhen, width: 412);
      expect(tester.getSize(card()).height, closeTo(202, 1));
      final grid = cells(tester);
      expect(
        (grid[23].$1.left - grid.first.$1.left) / 23,
        closeTo(13.05, 0.05),
      );
      for (final (cell, _) in grid) {
        expect(cell.width, closeTo(11.05, 1));
        expect(cell.height, closeTo(16, 1));
      }
    });

    for (final (locale, height) in [('de', 297.4), ('ro', 285.7)]) {
      testWidgets('360 $locale 2.0: the card is $height', (tester) async {
        await pump(tester, peakWhen, locale: Locale(locale), textScale: 2.0);
        expect(tester.getSize(card()).height, closeTo(height, 1));
      });
    }

    testWidgets('a Sunday week start puts Sunday in row 0', (tester) async {
      await pump(tester, peakWhen, weekStart: CalendarWeekStart.sunday);
      expect(weekdayLabels(tester), [
        'Sun',
        'Mon',
        'Tue',
        'Wed',
        'Thu',
        'Fri',
        'Sat',
      ]);
    });
  });

  group('the 12-hour clock', () {
    // intl writes the day period after a narrow no-break space.
    String hour(int hour) =>
        DateFormat.j('en').format(DateTime(2000, 1, 1, hour));

    test('the hour alone reads "12 AM"', () {
      expect(hour(0).replaceAll(' ', ' '), '12 AM');
    });

    testWidgets('labels the hours with their day period, step 6 at 1.0', (
      tester,
    ) async {
      await pump(tester, peakWhen, use24Hour: false);
      expect(hourLabels(tester), [hour(0), hour(6), hour(12), hour(18)]);
    });

    testWidgets('thins to step 12 at 2.0', (tester) async {
      await pump(tester, peakWhen, use24Hour: false, textScale: 2.0);
      expect(hourLabels(tester), [hour(0), hour(12)]);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('every hour label starts at or after the grid at $scale', (
        tester,
      ) async {
        await pump(tester, peakWhen, use24Hour: false, textScale: scale);
        final left = gridLeft(tester);
        for (final (text, rect) in hourAxis(tester)) {
          expect(rect.left, greaterThanOrEqualTo(left - 0.01), reason: text);
        }
      });
    }
  });

  group('ramp', () {
    for (final brightness in Brightness.values) {
      final scheme = brightness == Brightness.light
          ? AppTheme.light().colorScheme
          : AppTheme.dark().colorScheme;

      test('the four steps are the spec\'s lerps of the tokens, the empty '
          'cell the track, in $brightness', () {
        expect(ReportWhenChart.fillFor(scheme, 0), scheme.rowDivider);
        for (final (step, t) in [(1, 0.5), (2, 0.67), (3, 0.84), (4, 1.0)]) {
          expect(
            ReportWhenChart.fillFor(scheme, step),
            Color.lerp(scheme.rowGroup, scheme.primary, t),
          );
        }
      });

      testWidgets('each cell draws its step\'s fill in $brightness', (
        tester,
      ) async {
        await pump(tester, peakWhen, brightness: brightness);
        final grid = cells(tester);
        // A `Paint` stores its channels as 32-bit floats, so the expected
        // colour goes through one too.
        int painted(Color color) => (Paint()..color = color).color.toARGB32();
        int fill(int step) => painted(ReportWhenChart.fillFor(scheme, step));
        int drawn(int index) => grid[index].$2.toARGB32();
        expect(drawn(at(1, 18)), fill(4));
        expect(drawn(at(0, 18)), fill(4));
        expect(drawn(at(1, 19)), fill(3));
        expect(drawn(at(3, 7)), fill(2));
        expect(drawn(at(5, 10)), fill(1));
        expect(drawn(at(6, 0)), painted(scheme.rowDivider));
        expect(
          grid.where((cell) => cell.$2.toARGB32() == fill(0)),
          hasLength(ReportWhen.cellCount - 5),
        );
      });

      test('step 1 clears 2:1 against the card and every step is darker '
          'against it than the one before, in $brightness', () {
        double ratio(Color color) => MarkerContrast.contrastRatio(
          color.computeLuminance(),
          scheme.rowGroup.computeLuminance(),
        );
        expect(ratio(ReportWhenChart.fillFor(scheme, 1)), greaterThan(2));
        for (var step = 2; step <= 4; step++) {
          expect(
            ratio(ReportWhenChart.fillFor(scheme, step)),
            greaterThan(ratio(ReportWhenChart.fillFor(scheme, step - 1))),
            reason: 'step $step',
          );
        }
      });
    }

    test('the steps are linear quarters of the peak cell', () {
      expect(ReportWhenChart.stepFor(0, 600), 0);
      expect(ReportWhenChart.stepFor(1, 600), 1);
      expect(ReportWhenChart.stepFor(150, 600), 1);
      expect(ReportWhenChart.stepFor(151, 600), 2);
      expect(ReportWhenChart.stepFor(450, 600), 3);
      expect(ReportWhenChart.stepFor(600, 600), 4);
      expect(ReportWhenChart.stepFor(5, 0), 0);
    });
  });

  group('caption and semantics', () {
    testWidgets('the busiest day and hour, one node with the spoken label, '
        'the cells excluded', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, peakWhen);
      final words = ReportLabels(lookupAppLocalizations(const Locale('en')))
          .whenWords(
            peakWhen,
            weekStart: CalendarWeekStart.monday,
            use24Hour: true,
          )!;
      expect(find.text(words.caption), findsOneWidget);
      expect(words.caption, startsWith('Busiest: Tuesday'));
      final node = tester.getSemantics(
        find.bySemanticsIdentifier(SemanticsIds.reportWhen),
      );
      expect(node.label, words.spoken);
      expect(node.label, contains('Busiest day Tuesday'));
      expect(node.label, contains('34 timed days'));
      expect(node.childrenCount, 0, reason: 'the cells are not read');
      handle.dispose();
    });

    testWidgets('no busiest day: the grid without a caption, the section '
        'name spoken', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, quietWhen);
      expect(cells(tester), hasLength(ReportWhen.cellCount));
      expect(find.textContaining('Busiest'), findsNothing);
      expect(
        tester
            .getSemantics(find.bySemanticsIdentifier(SemanticsIds.reportWhen))
            .label,
        'When',
      );
      handle.dispose();
    });
  });

  // The details' tap (D14, D15, the details spec §3 and L).
  group('onTap', () {
    Finder inCard(Type type) =>
        find.descendant(of: card(), matching: find.byType(type));

    // Late: the date formats load with the first test.
    late final words = ReportLabels(lookupAppLocalizations(const Locale('en')))
        .whenWords(
          peakWhen,
          weekStart: CalendarWeekStart.monday,
          use24Hour: true,
        )!;

    testWidgets('wired: one target, the callback, a button that still reads '
        'its summary', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await pump(tester, peakWhen, onTap: () => taps++);
      expect(inCard(InkWell), findsOneWidget);
      expect(tester.getRect(inCard(InkWell)), tester.getRect(card()));
      await tester.tap(card());
      expect(taps, 1);
      final node = tester.getSemantics(
        find.bySemanticsIdentifier(SemanticsIds.reportWhen),
      );
      expect(
        node,
        isSemantics(
          label: words.spoken,
          isButton: true,
          hasTapAction: true,
          hint: 'Opens details',
        ),
      );
      expect(node.childrenCount, 0, reason: 'a cell is no target');
      handle.dispose();
    });

    testWidgets('wired: the chevron ends the caption line, the card keeps its '
        'height', (tester) async {
      await pump(tester, peakWhen);
      final unwired = tester.getSize(card()).height;
      await pump(tester, peakWhen, onTap: () {});
      expect(inCard(FormChevron), findsOneWidget);
      final chevron = tester.getRect(inCard(FormChevron));
      final caption = tester.getRect(find.text(words.caption));
      expect(chevron.bottom, closeTo(caption.bottom, 0.01));
      expect(
        chevron.right,
        closeTo(
          tester.getRect(card()).right - ReportMetrics.chartPaddingHorizontal,
          0.01,
        ),
      );
      expect(tester.getSize(card()).height, closeTo(unwired, 0.01));
    });

    testWidgets('no words: the chevron line alone', (tester) async {
      await pump(tester, quietWhen);
      final unwired = tester.getSize(card()).height;
      await pump(tester, quietWhen, onTap: () {});
      expect(inCard(FormChevron), findsOneWidget);
      expect(
        tester.getSize(card()).height,
        closeTo(
          unwired +
              ReportMetrics.chartCaptionGap +
              FormMetrics.captionLineHeight,
          0.01,
        ),
      );
      expect(
        tester.getRect(inCard(FormChevron)).right,
        closeTo(
          tester.getRect(card()).right - ReportMetrics.chartPaddingHorizontal,
          0.01,
        ),
      );
    });

    testWidgets('unwired: no chevron, no ink, no button', (tester) async {
      final handle = tester.ensureSemantics();
      for (final when in [peakWhen, quietWhen]) {
        await pump(tester, when);
        expect(inCard(FormChevron), findsNothing);
        expect(inCard(InkWell), findsNothing);
        expect(
          tester.getSemantics(
            find.bySemanticsIdentifier(SemanticsIds.reportWhen),
          ),
          isSemantics(isButton: false, hasTapAction: false),
        );
      }
      // Today's height: the geometry group's 202 at en 1.0.
      await pump(tester, peakWhen);
      expect(tester.getSize(card()).height, closeTo(202, 1));
      handle.dispose();
    });

    testWidgets('a caption whose one line leaves under the chevron\'s room: '
        'the caption at its full width, the chevron alone under it', (
      tester,
    ) async {
      // The card's text width that leaves the caption's line 10 dp of room.
      await pump(tester, peakWhen, width: 1000);
      final line = tester
          .renderObject<RenderParagraph>(find.text(words.caption))
          .getMaxIntrinsicWidth(double.infinity);
      final width =
          (line +
                  10 +
                  2 * RowMetrics.groupInset +
                  2 * ReportMetrics.chartPaddingHorizontal)
              .ceilToDouble();
      await pump(tester, peakWhen, width: width);
      final unwired = tester.getSize(card()).height;
      final unwiredCaption = tester.getRect(find.text(words.caption));
      await pump(tester, peakWhen, width: width, onTap: () {});
      expect(tester.getRect(find.text(words.caption)), unwiredCaption);
      expect(
        tester.getSize(card()).height,
        closeTo(unwired + FormMetrics.captionLineHeight, 0.01),
      );
      final chevron = tester.getRect(inCard(FormChevron));
      expect(chevron.top, greaterThanOrEqualTo(unwiredCaption.bottom));
      expect(
        chevron.right,
        closeTo(
          tester.getRect(card()).right - ReportMetrics.chartPaddingHorizontal,
          0.01,
        ),
      );
    });

    group('the caption cue', () {
      const caption = 'Most on Thursday · usually 6:00 PM – 7:00 PM';
      const style = TextStyle(
        fontSize: FormMetrics.captionSize,
        height: FormMetrics.captionLineHeight / FormMetrics.captionSize,
      );

      Future<void> pumpCue(
        WidgetTester tester,
        double width, {
        TextDirection direction = TextDirection.ltr,
        bool boldText = false,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(boldText: boldText),
              child: Directionality(textDirection: direction, child: child!),
            ),
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: reportChartCaptionLine(
                      caption,
                      style,
                      TextScaler.noScaling,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }

      Future<double> lineWidth(WidgetTester tester, {bool bold = false}) async {
        await pumpCue(tester, 1000, boldText: bold);
        return tester
            .renderObject<RenderParagraph>(find.text(caption))
            .textSize
            .width;
      }

      testWidgets('room on the last line: the chevron ends it, no height '
          'added', (tester) async {
        final line = await lineWidth(tester);
        await pumpCue(tester, line + 40);
        final text = tester.getRect(find.text(caption));
        final chevron = tester.getRect(find.byType(FormChevron));
        expect(chevron.center.dy, closeTo(text.center.dy, 0.01));
        expect(chevron.right, closeTo(line + 40, 0.01));
        expect(
          tester.getSize(find.byType(Column).last).height,
          closeTo(
            ReportMetrics.chartCaptionGap + FormMetrics.captionLineHeight,
            0.01,
          ),
        );
      });

      testWidgets('a full last line: the chevron alone on the line under '
          'the caption, which keeps its full width', (tester) async {
        final line = await lineWidth(tester);
        await pumpCue(tester, line + 10);
        final text = tester.getRect(find.text(caption));
        final chevron = tester.getRect(find.byType(FormChevron));
        expect(text.height, closeTo(FormMetrics.captionLineHeight, 0.01));
        expect(chevron.top, greaterThanOrEqualTo(text.bottom));
        expect(chevron.right, closeTo(line + 10, 0.01));
      });

      testWidgets('right to left: the chevron at the line\'s end, the left', (
        tester,
      ) async {
        final line = await lineWidth(tester);
        await pumpCue(tester, line + 40, direction: TextDirection.rtl);
        final chevron = tester.getRect(find.byType(FormChevron));
        expect(chevron.left, closeTo(0, 0.01));
        expect(
          chevron.center.dy,
          closeTo(tester.getRect(find.text(caption)).center.dy, 0.01),
        );
      });

      testWidgets('bold text is measured bold', (tester) async {
        final regular = await lineWidth(tester);
        final bold = await lineWidth(tester, bold: true);
        // Room for the chevron beside the regular line, not the bold one.
        final room = ReportMetrics.cueGap + FormMetrics.chevronSize + 2;
        expect(bold - regular, greaterThan(2));
        await pumpCue(tester, regular + room, boldText: true);
        expect(
          tester.getRect(find.byType(FormChevron)).top,
          greaterThanOrEqualTo(tester.getRect(find.text(caption)).bottom),
        );
      });
    });

    testWidgets('German at 2.0 on 360, wired, lays out at the unwired height', (
      tester,
    ) async {
      await pump(tester, peakWhen, locale: const Locale('de'), textScale: 2.0);
      final unwired = tester.getSize(card()).height;
      await pump(
        tester,
        peakWhen,
        locale: const Locale('de'),
        textScale: 2.0,
        onTap: () {},
      );
      expect(tester.takeException(), isNull);
      expect(inCard(FormChevron), findsOneWidget);
      expect(tester.getSize(card()).height, closeTo(unwired, 0.01));
    });
  });

  testWidgets('no layout error across the matrix', (tester) async {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final locale in const ['en', 'de', 'ro']) {
        for (final width in [360.0, 412.0]) {
          for (final brightness in Brightness.values) {
            await pump(
              tester,
              peakWhen,
              locale: Locale(locale),
              textScale: scale,
              width: width,
              brightness: brightness,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '$locale $scale $width $brightness',
            );
          }
        }
      }
    }
  });
}
