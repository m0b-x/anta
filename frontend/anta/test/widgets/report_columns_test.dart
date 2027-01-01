import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/report_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/report_cards.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_group_stack.dart';
import 'package:anta/widgets/report_totals_card.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/report_fixture.dart';

/// The Report's cards on the Mac (`docs/macos-overview.md` V4, V19, V24, V25):
/// each kind on its side of one scroll, one column where there is no room or
/// no card for a second, and what the phone keeps under the finger kept under
/// the pointer in either column.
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
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ReportScreen(
          report: report,
          folds: folds,
          cards: cards,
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

    testWidgets('with no card on a side there is one', (tester) async {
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
      expectOneColumn(tester, width: 640);

      var cards = ReportCards.defaults;
      for (final kind in cards.order.take(start.length)) {
        cards = cards.toggled(kind, false);
      }
      await pumpReport(tester, ReportFixture.report(), cards: cards);
      expectOneColumn(tester, width: 640);
      expect(labelsAt(tester, startLeft), end);
    }, variant: whole);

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
      await scrollPast(tester, labelOf('When'), past: 4);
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

    for (final (card, here, across) in [
      (ReportCard.categories, 'Categories', 'Balance'),
      (ReportCard.missed, 'Missed', 'Categories'),
    ]) {
      testWidgets('a header\'s close in ${card.name} keeps both columns where '
          'they were', (tester) async {
        await pumpReport(tester, ReportFixture.report());
        await scrollPast(tester, labelOf(here), past: -200);
        final offset = scroll.offset;
        final tops = (
          topOf(tester, header(card)),
          topOf(tester, labelOf(across)),
        );
        await tester.tap(header(card));
        await tester.pump();
        expect(folds.isOpen(card, ReportFixture.dailyCategory), isFalse);
        expect(scroll.offset, offset);
        expect((
          topOf(tester, header(card)),
          topOf(tester, labelOf(across)),
        ), tops);
      }, variant: window);

      testWidgets('"Show less" in ${card.name} holds the clicked row; the '
          'other column moves by what left', (tester) async {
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

        await tester.tap(more(card));
        await tester.pump();
        expect(topOf(tester, more(card)), closeTo(clicked, 1));
        expect(scroll.offset, lessThan(offset - 400));
        expect(
          topOf(tester, labelOf(across)),
          closeTo(other + offset - scroll.offset, 0.01),
        );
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

  testWidgets('a total\'s figure is 22 and bold on the Mac', (tester) async {
    expect(ReportMetrics.tileValueSize, 22);
    await pumpReport(tester, ReportFixture.report());
    final figures = <TextStyle>{};
    for (final text in tester.widgetList<RichText>(
      find.descendant(
        of: byId(SemanticsIds.reportTile('events')),
        matching: find.byType(RichText),
      ),
    )) {
      text.text.visitChildren((span) {
        final style = span.style;
        if (style?.fontSize == ReportMetrics.tileValueSize) {
          figures.add(style!);
        }
        return true;
      });
    }
    expect(figures.single.fontWeight, FontWeight.w700);
  }, variant: window);
}
