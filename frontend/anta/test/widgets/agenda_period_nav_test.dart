import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'package:anta/constants/form_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/widgets/agenda_period_nav.dart';

import 'support/layout_errors.dart';

/// The row above a month grid or a year overview, shared by the day list and
/// the overview page. Tier 3 (D6, D11 of
/// `docs/calendar-language-tier-3-roadmap.md`) gave it ids a flow can hit
/// and a title that may take two lines in a box measured over the year's
/// twelve month titles, so paging never moves what sits under the row.
void main() {
  const previousId = 'day-list-nav-previous';
  const nextId = 'day-list-nav-next';
  const todayId = 'day-list-nav-today';
  const titleId = 'day-list-nav-title';

  SemanticsData dataOf(WidgetTester tester, String id) =>
      tester.getSemantics(find.bySemanticsIdentifier(id)).getSemanticsData();

  Future<List<FlutterErrorDetails>> pumpNav(
    WidgetTester tester, {
    required String title,
    DateTime? month,
    List<String>? titleTemplates,
    String? subtitle,
    String? compactSubtitle,
    String? subtitleTemplate,
    bool subtitleLive = false,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Size? size,
    VoidCallback? onPrevious,
    VoidCallback? onNext,
    VoidCallback? onToday,
    ValueChanged<BuildContext>? onTitleTap,
    bool withIds = false,
    String? hostIdentifier,
  }) async {
    if (size != null) {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
    }
    return layoutErrorsDuring(() async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Semantics(
              // The day list's `day-list-body` container, as a host.
              identifier: hostIdentifier,
              child: Column(
                children: [
                  AgendaPeriodNav(
                    title: title,
                    month: month,
                    titleTemplates: titleTemplates,
                    subtitle: subtitle,
                    compactSubtitle: compactSubtitle,
                    subtitleTemplate: subtitleTemplate,
                    subtitleLive: subtitleLive,
                    previousTooltip: 'Previous month',
                    nextTooltip: 'Next month',
                    todayTooltip: 'This month',
                    titleTooltip: 'Jump to a month',
                    onPrevious: onPrevious,
                    onNext: onNext,
                    onToday: onToday,
                    onTitleTap: onTitleTap,
                    previousIdentifier: withIds ? previousId : null,
                    nextIdentifier: withIds ? nextId : null,
                    todayIdentifier: withIds ? todayId : null,
                    titleIdentifier: withIds ? titleId : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    });
  }

  double rowHeight(WidgetTester tester) =>
      tester.getSize(find.byType(AgendaPeriodNav)).height;

  String german(int month) =>
      DateFormat.yMMMM('de').format(DateTime(2026, month));

  testWidgets('the four ids land on the controls, each one node with its '
      'tooltip and its tap', (tester) async {
    var previous = 0, next = 0, today = 0, jumps = 0;
    await pumpNav(
      tester,
      title: 'October 2026',
      month: DateTime.utc(2026, 10, 1),
      onPrevious: () => previous++,
      onNext: () => next++,
      onToday: () => today++,
      onTitleTap: (_) => jumps++,
      withIds: true,
    );

    expect(dataOf(tester, previousId).tooltip, 'Previous month');
    expect(dataOf(tester, nextId).tooltip, 'Next month');
    expect(dataOf(tester, todayId).tooltip, 'This month');
    final title = dataOf(tester, titleId);
    expect(title.label, contains('October 2026'));
    expect(title.tooltip, 'Jump to a month');
    expect(title.hasAction(SemanticsAction.tap), isTrue);
    for (final id in [previousId, nextId, todayId, titleId]) {
      expect(find.bySemanticsIdentifier(id), findsOneWidget);
      await tester.tap(find.bySemanticsIdentifier(id));
      await tester.pumpAndSettle();
    }
    expect((previous, next, today, jumps), (1, 1, 1, 1));
  });

  testWidgets('the title is the header\'s 17 / 500 and the count the caption '
      'role, 13 / 400 in onSurfaceVariant (D33)', (tester) async {
    await pumpNav(
      tester,
      title: 'October 2026',
      month: DateTime.utc(2026, 10, 1),
      subtitle: '12 entries',
      onTitleTap: (_) {},
    );
    final title = tester.widget<Text>(find.text('October 2026')).style!;
    expect(title.fontSize, FormMetrics.headerTitleSize);
    expect(title.fontWeight, FontWeight.w500);
    final count = tester.widget<Text>(find.text('12 entries')).style!;
    final colorScheme = Theme.of(
      tester.element(find.text('12 entries')),
    ).colorScheme;
    expect(count.fontSize, FormMetrics.captionSize);
    expect(count.fontWeight, FontWeight.w400);
    expect(count.color, colorScheme.onSurfaceVariant);
    // The two lines still fit the 48 dp slot: the row stays one height.
    expect(rowHeight(tester), AgendaPeriodNav.slot + 4);
  });

  for (final platform in const [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('on ${platform.name} the title control '
        '${platform == TargetPlatform.android ? 'speaks its tooltip as a hint' : 'carries no hint'}'
        ' (D33)', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        await pumpNav(
          tester,
          title: 'October 2026',
          month: DateTime.utc(2026, 10, 1),
          onTitleTap: (_) {},
          withIds: true,
        );
        final title = dataOf(tester, titleId);
        expect(title.flagsCollection.isButton, isTrue);
        expect(
          title.hint,
          platform == TargetPlatform.android ? 'Jump to a month' : isEmpty,
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('a title tap hands over the title\'s own context, so a menu '
      'can anchor to it', (tester) async {
    BuildContext? anchor;
    await pumpNav(
      tester,
      title: '2026',
      onTitleTap: (context) => anchor = context,
      withIds: true,
    );

    await tester.tap(find.bySemanticsIdentifier(titleId));
    await tester.pumpAndSettle();

    final box = anchor!.findRenderObject()! as RenderBox;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    expect(
      rect,
      tester.getRect(
        find
            .ancestor(of: find.text('2026'), matching: find.byType(InkWell))
            .first,
      ),
    );
    expect(
      rect.contains(tester.getCenter(find.text('2026'))),
      isTrue,
      reason: 'the box is the title, not the chevrons or the row',
    );
    expect(
      rect.width,
      lessThan(tester.getSize(find.byType(AgendaPeriodNav)).width / 2),
    );
  });

  testWidgets('without identifiers no node carries one — the overview and '
      'the Dates sheet are untouched', (tester) async {
    await pumpNav(
      tester,
      title: 'October 2026',
      month: DateTime.utc(2026, 10, 1),
      onPrevious: () {},
      onNext: () {},
      onToday: () {},
      onTitleTap: (_) {},
    );
    for (final id in [previousId, nextId, todayId, titleId]) {
      expect(find.bySemanticsIdentifier(id), findsNothing);
    }
  });

  testWidgets('null callbacks disable the buttons in place, and a title '
      'without a tap is no jump control', (tester) async {
    await pumpNav(tester, title: '2026');

    IconButton button(IconData icon) =>
        tester.widget<IconButton>(find.widgetWithIcon(IconButton, icon));
    expect(button(Icons.chevron_left_rounded).onPressed, isNull);
    expect(button(Icons.chevron_right_rounded).onPressed, isNull);
    expect(button(Icons.today_rounded).onPressed, isNull);
    expect(find.byIcon(Icons.today_rounded), findsOneWidget);
    expect(find.byIcon(Icons.arrow_drop_down_rounded), findsNothing);

    await pumpNav(tester, title: '2026', onTitleTap: (_) {});
    expect(find.byIcon(Icons.arrow_drop_down_rounded), findsOneWidget);
  });

  testWidgets('at 100 % the measured box is one line: the row is the 48 dp '
      'slot plus its air, for a month and for a year alike', (tester) async {
    await pumpNav(
      tester,
      title: 'September 2026',
      month: DateTime.utc(2026, 9, 1),
      onTitleTap: (_) {},
    );
    final text = tester.widget<Text>(find.text('September 2026'));
    expect(text.maxLines, FormMetrics.periodTitleMaxLines);
    expect(text.softWrap, isTrue);
    final lineHeight = tester.getSize(find.text('September 2026')).height;
    expect(rowHeight(tester), AgendaPeriodNav.slot + 4);

    await pumpNav(tester, title: '2026', onTitleTap: (_) {});
    expect(tester.getSize(find.text('2026')).height, lineHeight);
    expect(rowHeight(tester), AgendaPeriodNav.slot + 4);
  });

  testWidgets('on a narrow phone the row is one height for "Juli 2026" and '
      '"September 2026": the box is measured over the year, not the title', (
    tester,
  ) async {
    // At 100 % in the test font "Juli 2026" fits the title's width and
    // "September 2026" takes two lines — the pair that tells a measured box
    // from a content-tall one.
    await pumpNav(
      tester,
      title: german(7),
      month: DateTime.utc(2026, 7, 1),
      locale: const Locale('de'),
      size: const Size(360, 780),
      onTitleTap: (_) {},
    );
    final oneLine = tester.getSize(find.text('Juli 2026')).height;
    final juli = rowHeight(tester);

    await pumpNav(
      tester,
      title: german(9),
      month: DateTime.utc(2026, 9, 1),
      locale: const Locale('de'),
      size: const Size(360, 780),
      onTitleTap: (_) {},
    );
    final twoLines = tester.getSize(find.text('September 2026')).height;
    expect(twoLines, moreOrLessEquals(2 * oneLine, epsilon: 0.01));
    expect(rowHeight(tester), juli);
    expect(juli, greaterThan(AgendaPeriodNav.slot + 4));
  });

  testWidgets('at 200 % German on a narrow phone the title wraps to two '
      'lines with no overflow, and every month of the year is one row '
      'height', (tester) async {
    final yearErrors = await pumpNav(
      tester,
      title: '2026',
      locale: const Locale('de'),
      textScale: 2.0,
      size: const Size(360, 780),
      onTitleTap: (_) {},
    );
    expect(yearErrors, isEmpty);
    final oneLine = tester.getSize(find.text('2026')).height;

    final heights = <double>[];
    double? september;
    for (var month = DateTime.january; month <= DateTime.december; month++) {
      final errors = await pumpNav(
        tester,
        title: german(month),
        month: DateTime.utc(2026, month, 1),
        subtitle: '3 Termine · 1 verpasst',
        locale: const Locale('de'),
        textScale: 2.0,
        size: const Size(360, 780),
        onTitleTap: (_) {},
      );
      expect(errors, isEmpty, reason: german(month));
      heights.add(rowHeight(tester));
      if (month == DateTime.september) {
        final title = find.text('September 2026');
        september = tester.getSize(title).height;
        expect(
          tester.widget<Text>(title).maxLines,
          FormMetrics.periodTitleMaxLines,
        );
      }
    }
    expect(heights.toSet(), hasLength(1), reason: '$heights');
    expect(september, moreOrLessEquals(2 * oneLine, epsilon: 0.01));
  });

  testWidgets('the count is its own semantics node whatever encloses the '
      'row — never the label of a container above it, as it was under the '
      "day list's body on the device", (tester) async {
    const count = '3 Termine · 1 verpasst';
    await pumpNav(
      tester,
      title: '2026',
      subtitle: count,
      onTitleTap: (_) {},
      withIds: true,
      hostIdentifier: 'host',
    );
    expect(dataOf(tester, 'host').label, isEmpty);
    expect(find.bySemanticsLabel(count), findsOneWidget);
    expect(dataOf(tester, titleId).label, isNot(contains(count)));
  });

  testWidgets('the count is a live region only when asked: without the '
      'parameter its node is as before (BM)', (tester) async {
    const count = '3 Termine · 1 verpasst';
    final handle = tester.ensureSemantics();
    Semantics countNode() => tester.widget<Semantics>(
      find
          .ancestor(of: find.text(count), matching: find.byType(Semantics))
          .first,
    );
    SemanticsData countData() =>
        tester.getSemantics(find.text(count)).getSemanticsData();

    // Off, the default every other nav of the app takes: the node sets no
    // live-region property at all, as before the parameter.
    await pumpNav(tester, title: '2026', subtitle: count);
    expect(countNode().container, isTrue);
    expect(countNode().properties.liveRegion, isNull);
    expect(countData().flagsCollection.isLiveRegion, isFalse);
    expect(countData().label, count);

    await pumpNav(tester, title: '2026', subtitle: count, subtitleLive: true);
    expect(countNode().container, isTrue);
    expect(countData().flagsCollection.isLiveRegion, isTrue);
    expect(countData().label, count);
    handle.dispose();
  });

  testWidgets('a count too long for its slot shrinks to fit rather than '
      'cuts, between the chevron and the today slot, and the row is as tall '
      'as with a short count', (tester) async {
    const long = '32 Einträge · 1 verpasst';
    final errors = await pumpNav(
      tester,
      title: '2026',
      subtitle: long,
      locale: const Locale('de'),
      textScale: 2.0,
      size: const Size(360, 780),
      onTitleTap: (_) {},
    );
    expect(errors, isEmpty);
    final paragraph = tester.renderObject<RenderParagraph>(find.text(long));
    expect(paragraph.didExceedMaxLines, isFalse);
    final drawn = tester.getRect(find.text(long));
    expect(drawn.width, lessThan(paragraph.size.width));
    final previous = tester.getRect(
      find.widgetWithIcon(IconButton, Icons.chevron_left_rounded),
    );
    final today = tester.getRect(
      find.widgetWithIcon(IconButton, Icons.today_rounded),
    );
    expect(drawn.left, greaterThanOrEqualTo(previous.right));
    expect(drawn.right, lessThanOrEqualTo(today.left));
    final tall = rowHeight(tester);

    await pumpNav(
      tester,
      title: '2026',
      subtitle: '8 Einträge',
      locale: const Locale('de'),
      textScale: 2.0,
      size: const Size(360, 780),
      onTitleTap: (_) {},
    );
    expect(rowHeight(tester), tall);
  });

  group('a subtitle template (the report band, S4 Q)', () {
    const full = '31 events · 2 of 3 goals on pace';
    const compact = '31 events · 3 missed';

    /// The count's box between the chevron and the today slot at 360,
    /// and the test font's advance of one character at 1.0, read off the
    /// drawn count: its glyphs are all one width, so a template's width is
    /// its length times this.
    Future<({double box, double em})> measure(WidgetTester tester) async {
      await pumpNav(
        tester,
        title: '2026',
        subtitle: compact,
        size: const Size(360, 780),
      );
      final previous = tester.getRect(
        find.widgetWithIcon(IconButton, Icons.chevron_left_rounded),
      );
      final today = tester.getRect(
        find.widgetWithIcon(IconButton, Icons.today_rounded),
      );
      final drawn = tester.renderObject<RenderParagraph>(find.text(compact));
      return (
        box: today.left - previous.right,
        em: drawn.size.width / compact.length,
      );
    }

    testWidgets('a template that fits at 1.0 draws the subtitle, at 2.0 too '
        'where it shrinks to no less than the 1.0 size', (tester) async {
      final (:box, :em) = await measure(tester);
      final fits = '8' * (box / em).floor();
      for (final scale in [1.0, 2.0]) {
        final errors = await pumpNav(
          tester,
          title: '2026',
          subtitle: full,
          compactSubtitle: compact,
          subtitleTemplate: fits,
          textScale: scale,
          size: const Size(360, 780),
        );
        expect(errors, isEmpty);
        expect(find.text(full), findsOneWidget, reason: '$scale');
        expect(find.text(compact), findsNothing, reason: '$scale');
      }
    });

    testWidgets('a template wider than the box falls back to the compact '
        'subtitle on a row of the same height', (tester) async {
      final (:box, :em) = await measure(tester);
      final tall = rowHeight(tester);
      final wide = '8' * ((box / em).floor() + 2);
      await pumpNav(
        tester,
        title: '2026',
        subtitle: full,
        compactSubtitle: compact,
        subtitleTemplate: wide,
        size: const Size(360, 780),
      );
      expect(find.text(compact), findsOneWidget);
      expect(find.text(full), findsNothing);
      expect(rowHeight(tester), tall);
    });

    testWidgets('no template, or no compact form, draws the subtitle as it '
        'always has', (tester) async {
      final (:box, :em) = await measure(tester);
      final wide = '8' * ((box / em).floor() + 2);
      await pumpNav(
        tester,
        title: '2026',
        subtitle: wide,
        compactSubtitle: compact,
        size: const Size(360, 780),
      );
      expect(find.text(wide), findsOneWidget);
      await pumpNav(
        tester,
        title: '2026',
        subtitle: full,
        subtitleTemplate: wide,
        size: const Size(360, 780),
      );
      expect(find.text(full), findsOneWidget);
    });
  });

  testWidgets("a year's twelve titles are laid out once per key: a rebuild or "
      'a page inside the year lays out none, another year, text scale, '
      'locale or width lays them out again', (tester) async {
    // Years no other case shows, so the cache this file shares is cold for
    // them whichever cases ran first.
    final start = AgendaPeriodNav.measurementCount;
    int measured() => AgendaPeriodNav.measurementCount - start;
    Future<void> show(
      String title,
      DateTime month, {
      Locale locale = const Locale('en'),
      double textScale = 1.0,
      Size? size,
    }) => pumpNav(
      tester,
      title: title,
      month: month,
      locale: locale,
      textScale: textScale,
      size: size,
      onTitleTap: (_) {},
    );

    await show('March 2031', DateTime.utc(2031, 3, 1));
    expect(measured(), 1);

    // The same nav rebuilt, as a day tap in the day list rebuilds it.
    await show('March 2031', DateTime.utc(2031, 3, 1));
    expect(measured(), 1);

    // A page inside the year: the builder draws the new title, in the box
    // it already knew.
    final box = rowHeight(tester);
    await show('April 2031', DateTime.utc(2031, 4, 1));
    expect(find.text('April 2031'), findsOneWidget);
    expect(rowHeight(tester), box);
    expect(measured(), 1);

    // A year nav lays out its one title and never asks for a year's twelve.
    await pumpNav(tester, title: '2031', onTitleTap: (_) {});
    expect(measured(), 1);

    await show('January 2032', DateTime.utc(2032, 1, 1));
    expect(measured(), 2, reason: 'another year');
    await show('January 2032', DateTime.utc(2032, 1, 1), textScale: 2.0);
    expect(measured(), 3, reason: 'another text scale');
    await show(
      'Januar 2032',
      DateTime.utc(2032, 1, 1),
      locale: const Locale('de'),
    );
    expect(measured(), 4, reason: 'another locale');
    await show(
      'January 2032',
      DateTime.utc(2032, 1, 1),
      size: const Size(360, 780),
    );
    expect(measured(), 5, reason: 'another width');

    // Back at the first width — a rotation back — the box is remembered.
    tester.view.reset();
    await show('January 2032', DateTime.utc(2032, 1, 1));
    expect(measured(), 5);
  });

  testWidgets('title templates fix the box: a short title sits in the box of '
      'the tallest template, measured once per key (slice 9a)', (tester) async {
    // Shapes no other case shows, so the shared cache is cold for them.
    const templates = [
      'Letzte 12 Monate',
      '2033',
      '10. Sept. – 28. Sept. 2033',
      '28. Sept. 2032 – 28. Sept. 2033',
    ];
    final start = AgendaPeriodNav.measurementCount;
    int measured() => AgendaPeriodNav.measurementCount - start;
    Future<void> show(String title, {List<String>? withTemplates}) => pumpNav(
      tester,
      title: title,
      titleTemplates: withTemplates,
      subtitle: '41 Einträge',
      locale: const Locale('de'),
      textScale: 2.0,
      size: const Size(360, 780),
      onTitleTap: (_) {},
    );

    await show('2033');
    final bare = rowHeight(tester);
    await show(templates.last);
    final tallest = rowHeight(tester);
    expect(tallest, greaterThan(bare), reason: 'the span takes two lines');
    expect(measured(), 0, reason: 'no templates, nothing cached');

    for (final title in templates) {
      await show(title, withTemplates: templates);
      expect(rowHeight(tester), tallest, reason: title);
    }
    expect(measured(), 1, reason: 'one layout of the templates per key');
  });

  testWidgets('the remembered boxes are bounded: past the cache size the '
      'least recently shown year is laid out again', (tester) async {
    final start = AgendaPeriodNav.measurementCount;
    int measured() => AgendaPeriodNav.measurementCount - start;
    Future<void> show(int year) => pumpNav(
      tester,
      title: 'January $year',
      month: DateTime.utc(year, 1, 1),
      onTitleTap: (_) {},
    );

    // One more year than the cache holds, every one new to it.
    const first = 2040;
    const size = AgendaPeriodNav.yearTitleCacheSize;
    for (var year = first; year <= first + size; year++) {
      await show(year);
    }
    expect(measured(), size + 1);

    // The newest is still remembered; the oldest was dropped for it.
    await show(first + size);
    expect(measured(), size + 1);
    await show(first);
    expect(measured(), size + 2);
  });
}
