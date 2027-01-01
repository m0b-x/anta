import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/report_cards.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/calendar_guide_try_report.dart';
import 'package:anta/widgets/calendar_guide_try_screen.dart';
import 'package:anta/widgets/card_columns.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_group_stack.dart';
import 'package:anta/widgets/report_totals_card.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/report_fixture.dart';

/// The Report's cards on the Mac (`docs/macos-overview.md` V4, V19, V24, V25):
/// each kind on its side of one scroll, one column where there is no room for a
/// second, and what the phone keeps under the finger kept under the pointer in
/// either column.
void main() {
  setUpAll(loadGoldenFonts);

  late ScrollController scroll;
  late ReportGroupFolds folds;
  late ValueNotifier<({int arms, int releases})> slack;

  setUp(() {
    publishReportCategories();
    scroll = ScrollController();
    folds = ReportGroupFolds();
    slack = ValueNotifier((arms: 0, releases: 0));
  });

  tearDown(() {
    CalendarCategories.updateCache(const []);
    scroll.dispose();
    slack.dispose();
  });

  Future<void> pumpReport(
    WidgetTester tester,
    CalendarReport? report, {
    ReportCards cards = ReportCards.defaults,
    Locale locale = const Locale('en'),
    ValueChanged<ReportCompare>? onCompare,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ReportScreen(
          report: report,
          folds: folds,
          cards: cards,
          onCompare: onCompare,
          scroll: scroll,
          slack: slack,
          onShrink: () =>
              slack.value = (arms: slack.value.arms + 1, releases: 0),
        ),
      ),
    );
    await tester.pump();
  }

  Finder byId(String id) => find.bySemanticsIdentifier(id, skipOffstage: false);

  Finder labelOf(String text) => find.byWidgetPredicate(
    (widget) => widget is FormSectionLabel && widget.text == text,
    skipOffstage: false,
  );

  double topOf(WidgetTester tester, Finder finder) =>
      tester.getTopLeft(finder).dy;

  /// Where the scroll begins on screen, under the band.
  double bodyTop(WidgetTester tester) =>
      topOf(tester, find.byType(CustomScrollView));

  /// The section labels whose left edge is [left], from the top down.
  List<String> labelsAt(WidgetTester tester, double left) {
    final labels =
        find
            .byType(FormSectionLabel, skipOffstage: false)
            .evaluate()
            .map((element) => element.widget as FormSectionLabel)
            .where(
              (label) =>
                  tester
                      .getTopLeft(find.byWidget(label, skipOffstage: false))
                      .dx ==
                  left,
            )
            .toList()
          ..sort(
            (a, b) => topOf(
              tester,
              find.byWidget(a, skipOffstage: false),
            ).compareTo(topOf(tester, find.byWidget(b, skipOffstage: false))),
          );
    return [for (final label in labels) label.text];
  }

  /// [label]'s top brought [past] above the top of the scroll.
  Future<void> scrollPast(
    WidgetTester tester,
    Finder label, {
    double past = 20,
  }) async {
    scroll.jumpTo(
      scroll.offset + topOf(tester, label) - bodyTop(tester) + past,
    );
    await tester.pump();
    expect(topOf(tester, label), closeTo(bodyTop(tester) - past, 0.01));
  }

  /// The scroll's end: the lists only estimate the rows they have not laid
  /// out, so it jumps until the end holds still.
  Future<void> toEnd(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      final end = scroll.position.maxScrollExtent;
      scroll.jumpTo(end);
      await tester.pump();
      if ((scroll.position.maxScrollExtent - end).abs() < 0.01) return;
    }
    fail('the scroll never held still at its end');
  }

  /// The styles of the Events tile's figure, which is larger than any word.
  Set<TextStyle> figuresOf(WidgetTester tester) {
    final figures = <TextStyle>{};
    for (final text in tester.widgetList<RichText>(
      find.descendant(
        of: byId(SemanticsIds.reportTile('events')),
        matching: find.byType(RichText),
      ),
    )) {
      if (text.text.toPlainText().contains(RegExp(r'^\d+$'))) {
        text.text.visitChildren((span) {
          if (span.style case final style? when (style.fontSize ?? 0) > 20) {
            figures.add(style);
          }
          return true;
        });
      }
    }
    return figures;
  }

  const start = [
    'Goals',
    'Insights',
    'Due soon',
    'Totals',
    'Records',
    'Months',
    'Categories',
    'By tag',
  ];
  const end = ['Over time', 'When', 'Balance', 'Missed', 'Ahead'];
  // The body is as wide as the window here: 1040 is what the sidebar leaves
  // of 1280, and its columns are 486. The height draws every card at once.
  const startLeft = 22.0;
  const endLeft = 22.0 + 486 + 24;
  const whole = MacLayoutVariant(surface: Size(1040, 4000));
  const window = MacLayoutVariant(surface: Size(1040, 800));

  group('the columns', () {
    testWidgets('each kind stands on its side, and the page\'s last group '
        'ends the second', (tester) async {
      await pumpReport(tester, ReportFixture.report());
      expect(labelsAt(tester, startLeft), start);
      expect(labelsAt(tester, endLeft), end);
      final footer = tester.getRect(byId(SemanticsIds.reportShowList));
      expect(footer.left, endLeft);
      expect(footer.width, 486);
      expect(footer.top, greaterThan(topOf(tester, labelOf('Ahead'))));
      expect(tester.takeException(), isNull);
    }, variant: whole);

    testWidgets('within a side the order is the person\'s own, and no card '
        'crosses over', (tester) async {
      final order = ReportCards.defaults.order;
      final cards = ReportCards.defaults
          .moved(order.indexOf(ReportCardKind.ahead), 0)
          .moved(order.length - 1, 1);
      expect(cards.order.first, ReportCardKind.ahead);
      var reversed = ReportCards.defaults;
      for (var i = 0; i < order.length - 1; i++) {
        reversed = reversed.moved(order.length - 1, i);
      }
      await pumpReport(tester, ReportFixture.report(), cards: cards);
      expect(labelsAt(tester, startLeft), start);
      expect(labelsAt(tester, endLeft).first, 'Ahead');
      await pumpReport(tester, ReportFixture.report(), cards: reversed);
      expect(labelsAt(tester, startLeft), start.reversed);
      expect(labelsAt(tester, endLeft), end.reversed);
    }, variant: whole);

    testWidgets('a card that grows or leaves moves none to the other side', (
      tester,
    ) async {
      await pumpReport(
        tester,
        ReportFixture.report(
          insights: const ['work', 'other'],
          when: false,
          tags: const [],
        ),
      );
      expect(labelsAt(tester, startLeft), [...start]..remove('By tag'));
      expect(labelsAt(tester, endLeft), [...end]..remove('When'));
    }, variant: whole);

    /// One column in the phone's order, from the start and at most 640 wide.
    void expectOneColumn(WidgetTester tester, {required double width}) {
      final columns = {
        for (final label
            in find.byType(FormSectionLabel, skipOffstage: false).evaluate())
          tester
              .getTopLeft(find.byWidget(label.widget, skipOffstage: false))
              .dx,
      };
      expect(columns, {startLeft});
      final footer = tester.getRect(byId(SemanticsIds.reportShowList));
      expect(footer.left, startLeft);
      expect(footer.width, width);
    }

    testWidgets('708 is two columns of 320', (tester) async {
      await pumpReport(tester, ReportFixture.report());
      expect(labelsAt(tester, startLeft), start);
      expect(labelsAt(tester, 22 + 320 + 24), end);
      expect(tester.takeException(), isNull);
    }, variant: const MacLayoutVariant(surface: Size(708, 5000)));

    testWidgets('under 708 there is one, in the phone\'s order', (
      tester,
    ) async {
      await pumpReport(tester, ReportFixture.report());
      expectOneColumn(tester, width: 640);
      expect(labelsAt(tester, startLeft), [...start, ...end]);
    }, variant: const MacLayoutVariant(surface: Size(707, 5000)));

    testWidgets('a side with no card keeps its column, the page\'s last group '
        'alone in the end one', (tester) async {
      await pumpReport(
        tester,
        ReportFixture.report(
          trend: false,
          when: false,
          balance: const {},
          missed: const [],
          ahead: const [],
        ),
      );
      expect(labelsAt(tester, startLeft), start);
      expect(labelsAt(tester, endLeft), isEmpty);
      final footer = tester.getRect(byId(SemanticsIds.reportShowList));
      expect((footer.left, footer.width), (endLeft, 486));

      var cards = ReportCards.defaults;
      for (final kind in cards.order.take(start.length)) {
        cards = cards.toggled(kind, false);
      }
      await pumpReport(tester, ReportFixture.report(), cards: cards);
      expect(labelsAt(tester, startLeft), isEmpty);
      expect(labelsAt(tester, endLeft), end);
      expect(tester.takeException(), isNull);
    }, variant: whole);

    testWidgets('the last end card marked away leaves every width and side as '
        'it was', (tester) async {
      CalendarReport only({List<ReportCategoryGroup>? missed}) =>
          ReportFixture.report(
            trend: false,
            when: false,
            balance: const {},
            missed: missed,
            ahead: const [],
          );
      await pumpReport(tester, only());
      expect(labelsAt(tester, endLeft), ['Missed']);
      final totals = tester.getRect(find.byType(ReportTotalsCard));

      await pumpReport(tester, only(missed: const []));
      expect(labelsAt(tester, endLeft), isEmpty);
      expect(tester.getRect(find.byType(ReportTotalsCard)), totals);
      expect(tester.getTopLeft(byId(SemanticsIds.reportShowList)).dx, endLeft);
    }, variant: whole);

    for (final locale in const [Locale('de'), Locale('ro')]) {
      testWidgets('columns of 320 hold every card in ${locale.languageCode}', (
        tester,
      ) async {
        final errors = await layoutErrorsDuring(
          () => pumpReport(tester, ReportFixture.report(), locale: locale),
        );
        expect(errors, isEmpty);
        final cards = find.byType(ReportTotalsCard);
        expect(tester.getSize(cards).width, 320);
        expect(scroll.position.maxScrollExtent, 0, reason: 'all is drawn');
        expect(labelsAt(tester, startLeft), hasLength(start.length));
        expect(labelsAt(tester, 22 + 320 + 24), hasLength(end.length));
      }, variant: const MacLayoutVariant(surface: Size(708, 5000)));
    }

    testWidgets('a saved view\'s Totals stand under the page\'s in columns', (
      tester,
    ) async {
      await pumpReport(tester, ReportFixture.report(besideView: true));
      final cards = find.byType(ReportTotalsCard);
      final (own, view) = (
        tester.getRect(cards.first),
        tester.getRect(cards.last),
      );
      expect((own.left, own.width), (startLeft, 486));
      expect((view.left, view.width), (startLeft, 486));
      expect(view.top, greaterThan(own.bottom));
      expect(tester.takeException(), isNull);
    }, variant: whole);

    for (final (width, sideBySide) in [(599.0, false), (600.0, true)]) {
      testWidgets('in one column of a body of $width they stand '
          '${sideBySide ? 'side by side' : 'one under the other'}', (
        tester,
      ) async {
        await pumpReport(tester, ReportFixture.report(besideView: true));
        final cards = find.byType(ReportTotalsCard);
        expect(
          tester.getTopLeft(cards.last).dy == tester.getTopLeft(cards.first).dy,
          sideBySide,
        );
      }, variant: MacLayoutVariant(surface: Size(width, 5000)));
    }

    testWidgets('the dashes before the first report have the place and the '
        'width the figures take', (tester) async {
      await pumpReport(tester, null);
      final dashes = tester.getRect(find.byType(ReportTotalsCard));
      expect(dashes.left, startLeft);
      await pumpReport(
        tester,
        ReportFixture.report(goals: false, insights: const [], dueSoon: false),
      );
      final figures = tester.getRect(find.byType(ReportTotalsCard));
      expect(figures.topLeft, dashes.topLeft);
      expect(figures.width, dashes.width);
    }, variant: window);

    testWidgets('without the Mac\'s layout a body as wide keeps one column', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1040, 5000);
      addTearDown(tester.view.reset);
      await pumpReport(tester, ReportFixture.report());
      expect(labelsAt(tester, 16), [...start, ...end]);
    });
  });

  group('a report read anew', () {
    testWidgets('holds a label of the first column; the second moves with the '
        'scroll', (tester) async {
      await pumpReport(tester, ReportFixture.report());
      await scrollPast(tester, labelOf('Totals'));
      final offset = scroll.offset;
      final totals = topOf(tester, labelOf('Totals'));
      final balance = topOf(tester, labelOf('Balance'));

      await pumpReport(
        tester,
        ReportFixture.report(insights: const ['work', 'other']),
      );
      expect(scroll.offset, greaterThan(offset));
      expect(topOf(tester, labelOf('Totals')), closeTo(totals, 0.01));
      expect(
        topOf(tester, labelOf('Balance')),
        closeTo(balance - (scroll.offset - offset), 0.01),
      );
      expect(labelsAt(tester, endLeft), containsAll(['When', 'Balance']));
      expect(tester.takeException(), isNull);
    }, variant: window);

    testWidgets('holds a label of the second column; the first moves with the '
        'scroll', (tester) async {
      await pumpReport(
        tester,
        ReportFixture.report(
          balance: const {LifeArea.health: 900, LifeArea.work: 2400},
        ),
      );
      await scrollPast(tester, labelOf('Missed'), past: 4);
      final offset = scroll.offset;
      final missed = topOf(tester, labelOf('Missed'));
      final categories = topOf(tester, labelOf('Categories'));

      await pumpReport(tester, ReportFixture.report());
      expect(scroll.offset, greaterThan(offset));
      expect(topOf(tester, labelOf('Missed')), closeTo(missed, 0.01));
      expect(
        topOf(tester, labelOf('Categories')),
        closeTo(categories - (scroll.offset - offset), 0.01),
      );
      expect(tester.takeException(), isNull);
    }, variant: window);

    testWidgets('a label whose card leaves hands over to the next one down '
        'its own column, not to a nearer one across', (tester) async {
      await pumpReport(tester, ReportFixture.report());
      // Further in than When is high, so the scroll has the room to follow.
      await scrollPast(tester, labelOf('When'), past: 60);
      final balance = topOf(tester, labelOf('Balance'));
      final when = topOf(tester, labelOf('When'));
      expect(
        [
          for (final text in start) topOf(tester, labelOf(text)),
        ].any((top) => top > when && top < balance),
        isTrue,
        reason: 'a label across stands between the two',
      );

      await pumpReport(tester, ReportFixture.report(when: false));
      expect(labelOf('When'), findsNothing);
      expect(
        topOf(tester, labelOf('Balance')),
        closeTo(balance, 0.01),
        reason: 'nothing under the card that left moves',
      );
    }, variant: window);
  });

  group('a fold', () {
    /// A group's header row in [card].
    Finder header(ReportCard card) =>
        byId(SemanticsIds.reportGroup(card.name, ReportFixture.dailyCategory));

    /// The group's disclosure row, only where it is laid out: past the lists'
    /// reach its element is kept, with no place of its own.
    Finder more(ReportCard card) => find.bySemanticsIdentifier(
      SemanticsIds.reportGroupMore(card.name, ReportFixture.dailyCategory),
    );

    /// How much of the scroll the group of [row] takes.
    double extentOf(WidgetTester tester, Finder row) => tester
        .renderObject<RenderSliver>(
          find.ancestor(of: row, matching: find.byType(SliverList)).first,
        )
        .geometry!
        .scrollExtent;

    for (final (card, here, across) in [
      (ReportCard.categories, 'Categories', 'Balance'),
      (ReportCard.missed, 'Missed', 'Categories'),
    ]) {
      testWidgets('a header\'s close in ${card.name} takes no jump back, as '
          '"Show less" does', (tester) async {
        await pumpReport(tester, ReportFixture.report());
        await scrollPast(tester, labelOf(here), past: -200);
        final offset = scroll.offset;
        final tops = (
          topOf(tester, header(card)),
          topOf(tester, labelOf(across)),
        );
        final rows = extentOf(tester, header(card));
        await tester.tap(header(card));
        await tester.pump();
        expect(folds.isOpen(card, ReportFixture.dailyCategory), isFalse);
        expect(extentOf(tester, header(card)), lessThan(rows - 100));
        expect(scroll.offset, offset);
        expect((
          topOf(tester, header(card)),
          topOf(tester, labelOf(across)),
        ), tops);
      }, variant: window);

      testWidgets('"Show less" in ${card.name} holds the clicked row; the '
          'scroll moves by the rows that left', (tester) async {
        await pumpReport(tester, ReportFixture.report());
        await scrollPast(tester, labelOf(here), past: -200);
        await tester.tap(more(card));
        await tester.pump();
        expect(find.text('Show less', skipOffstage: false), findsWidgets);
        // Down the long group a screen at a time, until its end is laid out.
        for (var i = 0; i < 60 && more(card).evaluate().isEmpty; i++) {
          scroll.jumpTo(scroll.offset + 400);
          await tester.pump();
        }
        scroll.jumpTo(
          scroll.offset + topOf(tester, more(card)) - bodyTop(tester) - 300,
        );
        await tester.pump();
        final clicked = topOf(tester, more(card));
        final offset = scroll.offset;
        final other = topOf(tester, labelOf(across));
        final extent = extentOf(tester, more(card));

        await tester.tap(more(card));
        await tester.pump();
        expect(topOf(tester, more(card)), closeTo(clicked, 1));
        final left = extent - extentOf(tester, more(card));
        expect(left, greaterThan(400));
        expect(offset - scroll.offset, closeTo(left, 1));
        expect(topOf(tester, labelOf(across)), closeTo(other + left, 1));
        await tester.pump();
        expect(topOf(tester, more(card)), closeTo(clicked, 1));
        expect(tester.takeException(), isNull);
      }, variant: window);
    }
  });

  group('the slack', () {
    testWidgets('a fold of the longer column at the scroll\'s end moves '
        'nothing: the room is measured from the longer one', (tester) async {
      folds.setExpanded(ReportCard.missed, ReportFixture.dailyCategory, true);
      await pumpReport(tester, ReportFixture.report(ahead: const []));
      await toEnd(tester);
      final bottom = topOf(tester, byId(SemanticsIds.reportShowList));
      final offset = scroll.offset;
      final less = byId(
        SemanticsIds.reportGroupMore(
          ReportCard.missed.name,
          ReportFixture.dailyCategory,
        ),
      );
      final clicked = topOf(tester, less);
      await tester.tap(less);
      await tester.pumpAndSettle();
      expect(scroll.offset, lessThan(offset));
      expect(topOf(tester, less), closeTo(clicked, 1));
      expect(
        topOf(tester, byId(SemanticsIds.reportShowList)),
        closeTo(bottom, 1),
      );
      expect(
        scroll.position.maxScrollExtent,
        greaterThanOrEqualTo(scroll.offset),
      );
    }, variant: window);

    testWidgets('a header closed at the end of the longer column leaves room '
        'for the offset, which drains on the way up', (tester) async {
      await pumpReport(
        tester,
        ReportFixture.report(missed: const [], ahead: const [], tags: const []),
      );
      await toEnd(tester);
      final end = scroll.offset;
      final last = find
          .bySemanticsIdentifier(RegExp(r'^report-group-categories-[a-z]+$'))
          .hitTestable()
          .last;
      final top = topOf(tester, last);
      await tester.tap(last);
      await tester.pumpAndSettle();
      expect(scroll.offset, end, reason: 'never clamped');
      expect(scroll.position.maxScrollExtent, closeTo(end, 0.01));
      expect(topOf(tester, last), closeTo(top, 0.01));

      scroll.jumpTo(0);
      await tester.pump();
      expect(scroll.position.maxScrollExtent, lessThan(end));
    }, variant: window);

    testWidgets('a header closed in the shorter column, its end in sight, '
        'changes nothing of the scroll', (tester) async {
      await pumpReport(tester, ReportFixture.report(ahead: const []));
      final missed = byId(
        SemanticsIds.reportGroup(
          ReportCard.missed.name,
          ReportFixture.dailyCategory,
        ),
      );
      await scrollPast(tester, labelOf('Missed'), past: -40);
      final (offset, end) = (scroll.offset, scroll.position.maxScrollExtent);
      expect(
        tester.getRect(byId(SemanticsIds.reportShowList)).bottom,
        lessThan(800),
      );
      await tester.tap(missed);
      await tester.pumpAndSettle();
      expect(
        folds.isOpen(ReportCard.missed, ReportFixture.dailyCategory),
        isFalse,
      );
      expect(scroll.offset, offset);
      expect(scroll.position.maxScrollExtent, closeTo(end, 0.01));
    }, variant: window);
  });

  group('the card last acted in', () {
    /// The button that marks [day]'s routine, in Missed.
    Finder mark(int day) => byId(
      SemanticsIds.reportRowPresence('e-daily', DateTime.utc(2026, 1, day)),
    );

    /// Months read at the top, Missed's rows in sight across from it.
    Future<void> readMonths(WidgetTester tester) async {
      await pumpReport(tester, ReportFixture.report());
      await scrollPast(tester, labelOf('Months'), past: 2);
      expect(topOf(tester, labelOf('Missed')), greaterThan(bodyTop(tester)));
      expect(mark(1).hitTestable(), findsOneWidget);
    }

    CalendarReport more() =>
        ReportFixture.report(insights: const ['work', 'other']);

    testWidgets('a click in the column that is not held holds its own card: a '
        'run of marks never moves under the pointer', (tester) async {
      await readMonths(tester);
      final row = topOf(tester, mark(1));
      final months = topOf(tester, labelOf('Months'));
      // The second mark is made before the first one's report is there.
      await tester.tap(mark(1));
      await tester.tap(mark(2));
      await pumpReport(tester, more());
      expect(topOf(tester, mark(1)), closeTo(row, 0.01));
      expect(topOf(tester, labelOf('Months')), greaterThan(months + 10));
      await pumpReport(tester, ReportFixture.report());
      expect(topOf(tester, mark(1)), closeTo(row, 0.01));

      // Nothing was done since: what comes from elsewhere holds the reader.
      await pumpReport(tester, more());
      expect(topOf(tester, labelOf('Months')), closeTo(months, 0.01));
      expect(topOf(tester, mark(1)), lessThan(row - 10));
    }, variant: window);

    testWidgets('a fold holds its card, by the pointer and by the keys', (
      tester,
    ) async {
      final header = byId(
        SemanticsIds.reportGroup(
          ReportCard.missed.name,
          ReportFixture.dailyCategory,
        ),
      );
      await pumpReport(tester, ReportFixture.report());
      await scrollPast(tester, labelOf('Records'));
      final at = topOf(tester, header);
      await tester.tap(header);
      await tester.pump();
      await pumpReport(tester, more());
      expect(topOf(tester, header), closeTo(at, 0.01));

      await scrollPast(tester, labelOf('Records'));
      final back = topOf(tester, header);
      Focus.of(
        tester.element(
          find.descendant(of: header, matching: find.byType(Text)).first,
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(
        folds.isOpen(ReportCard.missed, ReportFixture.dailyCategory),
        isTrue,
      );
      final offset = scroll.offset;
      await pumpReport(tester, ReportFixture.report());
      expect(scroll.offset, offset);
      expect(topOf(tester, header), closeTo(back, 0.01));
    }, variant: window);

    testWidgets('where its column keeps no label, one across is held', (
      tester,
    ) async {
      CalendarReport ending({bool cards = true}) => ReportFixture.report(
        insights: cards ? const ['work'] : const ['work', 'other'],
        trend: cards,
        when: false,
        balance: const {},
        missed: cards ? null : const [],
        ahead: const [],
      );
      await pumpReport(tester, ending());
      await scrollPast(tester, labelOf('Missed'));
      final missed = topOf(tester, labelOf('Missed'));
      final (:text, :top) = [
        for (final text in start)
          (text: text, top: topOf(tester, labelOf(text))),
      ].firstWhere((label) => label.top > missed);

      await pumpReport(tester, ending(cards: false));
      expect(labelsAt(tester, endLeft), isEmpty);
      expect(topOf(tester, labelOf(text)), closeTo(top, 0.01));
      expect(scroll.offset, greaterThan(0));
    }, variant: window);
  });

  group('a body that crosses the width of two columns', () {
    Future<void> resize(WidgetTester tester, double width) async {
      tester.view.physicalSize = Size(width, 800);
      await tester.pump();
    }

    for (final text in ['Months', 'Balance', 'Missed', 'Categories']) {
      testWidgets('keeps $text in place, to one column and back', (
        tester,
      ) async {
        await pumpReport(tester, ReportFixture.report());
        await scrollPast(tester, labelOf(text), past: 4);
        final top = topOf(tester, labelOf(text));
        for (final width in [707.0, 1040.0, 600.0, 760.0]) {
          await resize(tester, width);
          expect(
            topOf(tester, labelOf(text)),
            closeTo(top, 0.5),
            reason: 'at $width',
          );
          expect(
            labelsAt(tester, startLeft),
            width < 708 ? contains('Missed') : isNot(contains('Missed')),
          );
        }
        await tester.pump();
        expect(topOf(tester, labelOf(text)), closeTo(top, 0.5));
        expect(tester.takeException(), isNull);
      }, variant: window);
    }

    testWidgets('opens on the first card still, from the top', (tester) async {
      await pumpReport(tester, ReportFixture.report());
      for (final width in [700.0, 1040.0]) {
        await resize(tester, width);
        expect(scroll.offset, 0);
      }
    }, variant: window);

    testWidgets('holds the next label where a saved view\'s goes beside the '
        'page\'s', (tester) async {
      await pumpReport(tester, ReportFixture.report(besideView: true));
      final cards = find.byType(ReportTotalsCard);
      scroll.jumpTo(topOf(tester, cards.last) - bodyTop(tester));
      await tester.pump();
      final records = topOf(tester, labelOf('Records'));
      await resize(tester, 707);
      expect(topOf(tester, labelOf('Records')), closeTo(records, 0.5));
      expect(tester.takeException(), isNull);
    }, variant: window);

    testWidgets('keeps the focus in an end card and the menu of the last '
        'group', (tester) async {
      ReportCompare? picked;
      Future<void> pump() => pumpReport(
        tester,
        ReportFixture.report(missed: const [], ahead: const []),
        onCompare: (compare) => picked = compare,
      );
      await pump();
      final row = byId(SemanticsIds.reportCompare);
      await tester.ensureVisible(row);
      await tester.pump();
      final node = Focus.of(
        tester.element(
          find.descendant(of: row, matching: find.byType(Text)).first,
        ),
      )..requestFocus();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);
      await resize(tester, 700);
      expect(node.hasPrimaryFocus, isTrue);
      await resize(tester, 1040);
      expect(node.hasPrimaryFocus, isTrue);

      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await resize(tester, 700);
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.reportCompareLastYear),
      );
      await tester.pumpAndSettle();
      expect(picked, ReportCompare.lastYear);
    }, variant: window);
  });

  group('the order', () {
    /// Where the focus is, after each Tab from the page's start until it comes
    /// round or has gone [most] steps.
    Future<List<Rect>> tabbed(WidgetTester tester, {int most = 400}) async {
      final seen = <FocusNode>{};
      final rects = <Rect>[];
      for (var i = 0; i < most; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final node = FocusManager.instance.primaryFocus!;
        if (!seen.add(node)) break;
        final inBody =
            node.context!.findAncestorWidgetOfExactType<CustomScrollView>() !=
            null;
        if (inBody) rects.add(node.rect);
      }
      return rects;
    }

    testWidgets('of Tab is down the start column, then down the end one', (
      tester,
    ) async {
      await pumpReport(tester, ReportFixture.report());
      final rects = await tabbed(tester);
      final inEnd = [for (final rect in rects) rect.left >= endLeft];
      final turn = inEnd.indexOf(true);
      expect(turn, greaterThan(10));
      expect(inEnd.skip(turn), everyElement(isTrue));
      expect(inEnd.skip(turn).length, greaterThan(10));
      for (final column in [rects.take(turn), rects.skip(turn)]) {
        final tops = [for (final rect in column) rect.center.dy];
        // Two tiles and a row's button share a line.
        for (var i = 1; i < tops.length; i++) {
          expect(tops[i], greaterThan(tops[i - 1] - 20));
        }
      }
    }, variant: whole);

    testWidgets('of a screen reader is the same', (tester) async {
      await pumpReport(tester, ReportFixture.report());
      final titles = [
        for (final label in [...start, ...end]) label.toUpperCase(),
      ];
      final read = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      expect([
        for (final label in read)
          if (titles.contains(label)) label,
      ], titles);
    }, variant: whole);
  });

  testWidgets('an insight\'s click brings its group to the top of the start '
      'column', (tester) async {
    final category = CalendarCategories.builtInSeeds[3].id;
    await pumpReport(tester, ReportFixture.report(insights: [category]));
    await tester.tap(byId(SemanticsIds.reportInsight(0)));
    await tester.pumpAndSettle();
    final header = byId(
      SemanticsIds.reportGroup(ReportCard.categories.name, category),
    );
    expect(tester.getTopLeft(header).dx, startLeft);
    expect(topOf(tester, header), closeTo(bodyTop(tester), 1));
  }, variant: window);

  testWidgets('the guide\'s Report is the phone\'s on the Mac too', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    final world = GuideScreenWorld(now: () => DateTime(2026, 10, 14, 10))
      ..ensureCalendar(l10n);
    final view = GuideReportView(world, control: (name) => 'guide-$name')
      ..enter();
    addTearDown(world.dispose);
    addTearDown(view.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: view.build)),
      ),
    );
    expect(find.byType(SliverCardColumns), findsNothing);
    final totals = tester.getRect(find.byType(ReportTotalsCard));
    expect(totals.left, RowMetrics.groupInset);
    expect(totals.width, 1040 - 2 * RowMetrics.groupInset);
    final figures = figuresOf(tester);
    expect(figures.single.fontSize, 28);
    expect(figures.single.fontWeight, FontWeight.w500);
  }, variant: whole);

  testWidgets('a total\'s figure is 22 and bold on the Mac', (tester) async {
    await pumpReport(tester, ReportFixture.report());
    final figures = figuresOf(tester);
    expect(figures.single.fontSize, 22);
    expect(figures.single.fontWeight, FontWeight.w700);
  }, variant: window);
}
