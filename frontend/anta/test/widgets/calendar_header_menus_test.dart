import 'dart:ui' show CheckedState, SemanticsRole, Tristate;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_calendar/table_calendar.dart' show CalendarFormat;

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/widgets/calendar_guide_bar.dart';
import 'package:anta/widgets/calendar_header_menus.dart';
import 'package:anta/widgets/form_menu_item.dart';

import '../goldens/support/golden_fonts.dart';

/// The calendar's header menus (`docs/calendar-header-roadmap.md`): the view
/// menu behind the title and the ⋮ menu, as the calendar and the overview
/// both wear them.
void main() {
  Widget host({
    required Widget title,
    List<Widget> actions = const [],
    Widget? body,
    Brightness brightness = Brightness.light,
    Locale locale = const Locale('en'),
  }) {
    return MaterialApp(
      theme: brightness == Brightness.light
          ? AppTheme.light()
          : AppTheme.dark(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(
        appBar: AppBar(
          titleSpacing: CalendarViewMenu.titleSpacing,
          excludeHeaderSemantics: true,
          title: title,
          actions: actions,
        ),
        body: body,
      ),
    );
  }

  // Late: a semantics finder needs the test binding, which only exists once
  // a test is running.
  late final title = find.bySemanticsIdentifier(SemanticsIds.calendarViewMenu);
  late final more = find.bySemanticsIdentifier(SemanticsIds.calendarMore);
  late final calendarRow = find.bySemanticsIdentifier(
    SemanticsIds.calendarViewCalendar,
  );
  late final overviewRow = find.bySemanticsIdentifier(
    SemanticsIds.calendarOverviewOpen,
  );
  late final reportRow = find.bySemanticsIdentifier(
    SemanticsIds.calendarReportOpen,
  );
  late final checksRow = find.bySemanticsIdentifier(
    SemanticsIds.calendarChecksOpen,
  );
  late final monthRow = find.bySemanticsIdentifier(
    SemanticsIds.calendarFormatMonth,
  );
  late final weekRow = find.bySemanticsIdentifier(
    SemanticsIds.calendarFormatWeek,
  );

  SemanticsData dataOf(WidgetTester tester, Finder finder) =>
      tester.getSemantics(finder).getSemanticsData();

  Future<void> open(WidgetTester tester, Finder button) async {
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  group('view menu', () {
    Widget calendarTitle({
      CalendarFormat format = CalendarFormat.month,
      ValueChanged<CalendarViewPage>? onPage,
      ValueChanged<CalendarFormat>? onFormat,
      bool formatEnabled = true,
    }) {
      return CalendarViewMenu(
        page: CalendarViewPage.calendar,
        onPageSelected: onPage ?? (_) {},
        format: format,
        onFormatSelected: formatEnabled ? (onFormat ?? (_) {}) : null,
      );
    }

    testWidgets('the title names its page and opens the menu under itself', (
      tester,
    ) async {
      await tester.pumpWidget(host(title: calendarTitle()));
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_drop_down_rounded), findsOneWidget);

      await open(tester, title);

      for (final label in ['Overview', 'Month', '2 weeks', 'Week']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.byType(PopupMenuDivider), findsOneWidget);
      expect(
        tester.getTopLeft(calendarRow).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(title).dy),
        reason: 'a dropdown opens under its title, not over it',
      );
    });

    testWidgets('the current page and the current format wear the check', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(title: calendarTitle(format: CalendarFormat.twoWeeks)),
      );
      await open(tester, title);

      Finder checkIn(Finder row) =>
          find.descendant(of: row, matching: find.byIcon(Icons.check_rounded));
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
      expect(checkIn(calendarRow), findsOneWidget);
      expect(
        checkIn(
          find.bySemanticsIdentifier(SemanticsIds.calendarFormatTwoWeeks),
        ),
        findsOneWidget,
      );
      expect(checkIn(overviewRow), findsNothing);
      expect(checkIn(monthRow), findsNothing);
    });

    testWidgets('every row is a radio item carrying its checked state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(host(title: calendarTitle()));
      await open(tester, title);

      final calendar = dataOf(tester, calendarRow);
      expect(calendar.role, SemanticsRole.menuItemRadio);
      expect(calendar.flagsCollection.isChecked, CheckedState.isTrue);
      expect(calendar.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(calendar.label, contains('Calendar'));

      final overview = dataOf(tester, overviewRow);
      expect(overview.role, SemanticsRole.menuItemRadio);
      expect(overview.flagsCollection.isChecked, CheckedState.isFalse);
      expect(overview.hasAction(SemanticsAction.tap), isTrue);

      expect(
        dataOf(tester, monthRow).flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      expect(
        dataOf(tester, weekRow).flagsCollection.isChecked,
        CheckedState.isFalse,
      );
      handle.dispose();
    });

    testWidgets('the title is one button node: label, tooltip, id and tap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(host(title: calendarTitle()));

      final data = dataOf(tester, title);
      expect(data.label, 'Calendar');
      expect(data.tooltip, 'Switch view');
      expect(data.identifier, SemanticsIds.calendarViewMenu);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      // The page's name for the route announcement lives on the labelled
      // node: Android reads the first named node that has a label.
      expect(data.flagsCollection.isHeader, isTrue);
      expect(data.flagsCollection.namesRoute, isTrue);
      // Android never speaks a tooltip beside a label on focus, so the
      // tooltip's words are the hint there too.
      expect(data.hint, 'Switch view');
      expect(
        tester.getSize(title).height,
        greaterThanOrEqualTo(kMinInteractiveDimension),
      );
      handle.dispose();
    });

    testWidgets('on iOS the tooltip is the only carrier of "Switch view"', (
      tester,
    ) async {
      // VoiceOver folds a tooltip into the label, so a hint would say it
      // twice; iOS names routes its own way, as `AppBar` leaves it.
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(host(title: calendarTitle()));
        final data = dataOf(tester, title);
        expect(data.tooltip, 'Switch view');
        expect(data.hint, isEmpty);
        expect(data.flagsCollection.namesRoute, isFalse);
        expect(data.flagsCollection.isHeader, isTrue);
        handle.dispose();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('picking the other page calls back; the current one only '
        'closes the menu', (tester) async {
      final picked = <CalendarViewPage>[];
      await tester.pumpWidget(host(title: calendarTitle(onPage: picked.add)));

      await open(tester, title);
      await tester.tap(calendarRow);
      await tester.pumpAndSettle();
      expect(picked, isEmpty);
      expect(overviewRow, findsNothing, reason: 'the menu closed');

      await open(tester, title);
      await tester.tap(overviewRow);
      await tester.pumpAndSettle();
      expect(picked, [CalendarViewPage.overview]);
    });

    testWidgets('picking another format calls back; the current one does '
        'not', (tester) async {
      final picked = <CalendarFormat>[];
      await tester.pumpWidget(host(title: calendarTitle(onFormat: picked.add)));

      await open(tester, title);
      await tester.tap(monthRow);
      await tester.pumpAndSettle();
      expect(picked, isEmpty);

      await open(tester, title);
      await tester.tap(weekRow);
      await tester.pumpAndSettle();
      expect(picked, [CalendarFormat.week]);
    });

    testWidgets('the format rows are disabled, never hidden, until the grid '
        'can take one', (tester) async {
      final handle = tester.ensureSemantics();
      final colorScheme = AppTheme.lightScheme;
      await tester.pumpWidget(host(title: calendarTitle(formatEnabled: false)));
      await open(tester, title);

      expect(find.text('Week'), findsOneWidget);
      expect(
        dataOf(tester, weekRow).flagsCollection.isEnabled,
        Tristate.isFalse,
      );
      expect(
        tester.widget<Text>(find.text('Week')).style?.color,
        colorScheme.onSurface.withValues(alpha: FormMetrics.disabledOpacity),
      );

      // A disabled row takes no tap: the menu stays up.
      await tester.tap(weekRow, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(weekRow, findsOneWidget);

      // The page rows are unaffected.
      expect(
        dataOf(tester, overviewRow).flagsCollection.isEnabled,
        Tristate.isTrue,
      );
      handle.dispose();
    });

    testWidgets('the overview names itself and has no format group', (
      tester,
    ) async {
      final picked = <CalendarViewPage>[];
      await tester.pumpWidget(
        host(
          title: CalendarViewMenu(
            page: CalendarViewPage.overview,
            onPageSelected: picked.add,
          ),
        ),
      );
      expect(find.text('Overview'), findsOneWidget);

      await open(tester, title);
      expect(find.text('Month'), findsNothing);
      expect(find.byType(PopupMenuDivider), findsNothing);
      expect(
        find.descendant(
          of: overviewRow,
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );

      await tester.tap(calendarRow);
      await tester.pumpAndSettle();
      expect(picked, [CalendarViewPage.calendar]);
    });

    testWidgets('the third row opens the report, which names itself and '
        'checks its own row', (tester) async {
      final picked = <CalendarViewPage>[];
      await tester.pumpWidget(host(title: calendarTitle(onPage: picked.add)));

      await open(tester, title);
      expect(reportRow, findsOneWidget);
      expect(
        find.descendant(
          of: reportRow,
          matching: find.byIcon(Icons.bar_chart_rounded),
        ),
        findsOneWidget,
      );
      await tester.tap(reportRow);
      await tester.pumpAndSettle();
      expect(picked, [CalendarViewPage.report]);

      await tester.pumpWidget(
        host(
          title: CalendarViewMenu(
            page: CalendarViewPage.report,
            onPageSelected: picked.add,
          ),
        ),
      );
      expect(find.text('Report'), findsOneWidget);
      await open(tester, title);
      expect(
        find.descendant(
          of: reportRow,
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      await tester.tap(reportRow);
      await tester.pumpAndSettle();
      expect(picked, [CalendarViewPage.report], reason: 'the current page');
      await open(tester, title);
      await tester.tap(overviewRow);
      await tester.pumpAndSettle();
      expect(picked, [CalendarViewPage.report, CalendarViewPage.overview]);
    });

    testWidgets('the four pages are listed in order, Checks last, each with '
        'its id and glyph', (tester) async {
      await tester.pumpWidget(host(title: calendarTitle()));
      await open(tester, title);

      final rows = [calendarRow, overviewRow, reportRow, checksRow];
      for (var i = 1; i < rows.length; i++) {
        expect(
          tester.getTopLeft(rows[i]).dy,
          greaterThan(tester.getTopLeft(rows[i - 1]).dy),
          reason: 'row $i under row ${i - 1}',
        );
      }
      expect(
        tester.getTopLeft(checksRow).dy,
        lessThan(tester.getTopLeft(monthRow).dy),
        reason: 'the pages, then the formats',
      );
      expect(
        find.descendant(
          of: checksRow,
          matching: find.byIcon(Icons.fact_check_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text('Checks'), findsOneWidget);
    });

    testWidgets('on Checks the title names it, its row wears the check and '
        'the other three call back', (tester) async {
      final handle = tester.ensureSemantics();
      final picked = <CalendarViewPage>[];
      await tester.pumpWidget(
        host(
          title: CalendarViewMenu(
            page: CalendarViewPage.checks,
            onPageSelected: picked.add,
          ),
        ),
      );
      expect(find.text('Checks'), findsOneWidget);
      await open(tester, title);
      expect(find.byType(PopupMenuDivider), findsNothing);
      final checks = dataOf(tester, checksRow);
      expect(checks.role, SemanticsRole.menuItemRadio);
      expect(checks.flagsCollection.isChecked, CheckedState.isTrue);
      expect(
        dataOf(tester, reportRow).flagsCollection.isChecked,
        CheckedState.isFalse,
      );

      await tester.tap(checksRow);
      await tester.pumpAndSettle();
      expect(picked, isEmpty, reason: 'the current page');
      for (final row in [calendarRow, overviewRow, reportRow]) {
        await open(tester, title);
        await tester.tap(row);
        await tester.pumpAndSettle();
      }
      expect(picked, [
        CalendarViewPage.calendar,
        CalendarViewPage.overview,
        CalendarViewPage.report,
      ]);
      handle.dispose();
    });

    testWidgets('a menu told its pages lists only those, in the enum order', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          title: CalendarViewMenu(
            page: CalendarViewPage.overview,
            onPageSelected: (_) {},
            pages: const [
              CalendarViewPage.report,
              CalendarViewPage.calendar,
              CalendarViewPage.overview,
            ],
          ),
        ),
      );
      await open(tester, title);
      expect(checksRow, findsNothing);
      expect(find.text('Checks'), findsNothing);
      expect(
        tester.getTopLeft(calendarRow).dy,
        lessThan(tester.getTopLeft(overviewRow).dy),
      );
      expect(
        tester.getTopLeft(overviewRow).dy,
        lessThan(tester.getTopLeft(reportRow).dy),
      );
    });

    testWidgets('opening the menu drops focus, so closing it cannot raise the '
        'keyboard again', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        host(
          title: calendarTitle(),
          body: TextField(focusNode: focusNode),
        ),
      );
      focusNode.requestFocus();
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      // Only the check after closing means anything: an open popup route
      // holds focus whether or not the field was let go first.
      await open(tester, title);
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();
      expect(overviewRow, findsNothing);
      expect(focusNode.hasFocus, isFalse);
    });

    testWidgets('a long title ellipsizes before the glyph on a narrow bar', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(240, 600);
      await tester.pumpWidget(
        host(
          locale: const Locale('ro'),
          title: CalendarViewMenu(
            page: CalendarViewPage.overview,
            onPageSelected: (_) {},
          ),
          actions: [
            CalendarOverflowMenu(
              onAlerts: () {},
              onCategories: () {},
              onExport: () {},
              onGuide: () {},
              onSettings: () {},
            ),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      final glyph = tester.getRect(find.byIcon(Icons.arrow_drop_down_rounded));
      expect(glyph.width, CalendarViewMenu.glyphSize);
      expect(glyph.right, lessThanOrEqualTo(tester.getTopLeft(more).dx));
    });
  });

  group('overflow menu', () {
    Widget overflow({
      VoidCallback? onAlerts,
      VoidCallback? onCategories,
      VoidCallback? onExport,
      VoidCallback? onGuide,
      VoidCallback? onSettings,
      bool exportEnabled = true,
    }) {
      return CalendarOverflowMenu(
        onAlerts: onAlerts ?? () {},
        onCategories: onCategories ?? () {},
        onExport: exportEnabled ? (onExport ?? () {}) : null,
        onGuide: onGuide ?? () {},
        onSettings: onSettings ?? () {},
      );
    }

    testWidgets('Alerts, Categories, Export, then the guide and Calendar '
        'settings below the divider', (tester) async {
      await tester.pumpWidget(
        host(title: const Text('Calendar'), actions: [overflow()]),
      );
      expect(find.byIcon(Icons.more_vert), findsOneWidget);
      await open(tester, more);

      final alerts = tester.getTopLeft(find.text('Alerts')).dy;
      final categories = tester.getTopLeft(find.text('Categories')).dy;
      final export = tester.getTopLeft(find.text('Export events (.ics)')).dy;
      final divider = tester.getTopLeft(find.byType(PopupMenuDivider)).dy;
      final guide = tester.getTopLeft(find.text('How the calendar works')).dy;
      final settings = tester.getTopLeft(find.text('Calendar settings')).dy;
      expect(alerts, lessThan(categories));
      expect(categories, lessThan(export));
      expect(find.byIcon(Icons.category_rounded), findsOneWidget);
      expect(export, lessThan(divider));
      expect(divider, lessThan(guide));
      expect(guide, lessThan(settings));
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.text('List options'), findsNothing);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.overviewOptionsOpen),
        findsNothing,
      );
    });

    testWidgets('with onListOptions, List options comes first above its own '
        'divider, and the rest is unchanged (P)', (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        host(
          title: const Text('Overview'),
          actions: [
            CalendarOverflowMenu(
              onListOptions: () => opened++,
              onAlerts: () {},
              onCategories: () {},
              onExport: () {},
              onGuide: () {},
              onSettings: () {},
            ),
          ],
        ),
      );
      await open(tester, more);

      final options = find.bySemanticsIdentifier(
        SemanticsIds.overviewOptionsOpen,
      );
      final dividers = find.byType(PopupMenuDivider);
      expect(dividers, findsNWidgets(2));
      expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
      final optionsTop = tester.getTopLeft(find.text('List options')).dy;
      final firstDivider = tester.getTopLeft(dividers.first).dy;
      final alerts = tester.getTopLeft(find.text('Alerts')).dy;
      expect(optionsTop, lessThan(firstDivider));
      expect(firstDivider, lessThan(alerts));
      expect(
        tester.getTopLeft(find.text('Export events (.ics)')).dy,
        lessThan(tester.getTopLeft(dividers.last).dy),
      );

      await tester.tap(options);
      await tester.pumpAndSettle();
      expect(opened, 1);
    });

    testWidgets('each row calls its own callback', (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(
        host(
          title: const Text('Calendar'),
          actions: [
            overflow(
              onAlerts: () => calls.add('alerts'),
              onCategories: () => calls.add('categories'),
              onExport: () => calls.add('export'),
              onGuide: () => calls.add('guide'),
              onSettings: () => calls.add('settings'),
            ),
          ],
        ),
      );
      for (final (id, call) in [
        (SemanticsIds.calendarAlertsOpen, 'alerts'),
        (SemanticsIds.calendarMenuCategories, 'categories'),
        (SemanticsIds.calendarExport, 'export'),
        (SemanticsIds.calendarGuideOpen, 'guide'),
        (SemanticsIds.calendarSettingsOpen, 'settings'),
      ]) {
        await open(tester, more);
        await tester.tap(find.bySemanticsIdentifier(id));
        await tester.pumpAndSettle();
        expect(calls.last, call);
      }
      expect(calls, ['alerts', 'categories', 'export', 'guide', 'settings']);
    });

    testWidgets('Export is disabled while there is nothing to export', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var exports = 0;
      await tester.pumpWidget(
        host(
          title: const Text('Calendar'),
          actions: [overflow(onExport: () => exports++, exportEnabled: false)],
        ),
      );
      await open(tester, more);
      final export = find.bySemanticsIdentifier(SemanticsIds.calendarExport);
      expect(
        dataOf(tester, export).flagsCollection.isEnabled,
        Tristate.isFalse,
      );
      await tester.tap(export, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(exports, 0);
      handle.dispose();
    });

    testWidgets('opening it drops focus, so closing it cannot raise the '
        'keyboard again', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        host(
          title: const Text('Calendar'),
          actions: [overflow()],
          body: TextField(focusNode: focusNode),
        ),
      );
      focusNode.requestFocus();
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      await open(tester, more);
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();
      expect(find.text('Alerts'), findsNothing);
      expect(focusNode.hasFocus, isFalse);
    });
  });

  group('anatomy', () {
    for (final brightness in Brightness.values) {
      testWidgets('rows match the app menus (${brightness.name})', (
        tester,
      ) async {
        final scheme = brightness == Brightness.light
            ? AppTheme.lightScheme
            : AppTheme.darkScheme;
        await tester.pumpWidget(
          host(
            brightness: brightness,
            title: CalendarViewMenu(
              page: CalendarViewPage.calendar,
              onPageSelected: (_) {},
              format: CalendarFormat.month,
              onFormatSelected: (_) {},
            ),
          ),
        );
        await open(tester, title);

        final items = find.byWidgetPredicate((w) => w is PopupMenuItem);
        // Four pages, three formats.
        expect(items, findsNWidgets(7));
        for (final element in items.evaluate()) {
          final size = tester.getSize(find.byWidget(element.widget));
          expect(size.height, AppTheme.menuItemHeight);
          expect(size.width, greaterThanOrEqualTo(AppTheme.menuWidth));
          expect(size.width, lessThanOrEqualTo(AppTheme.menuMaxWidth));
        }
        expect(
          (tester.widget(find.byType(PopupMenuDivider)) as PopupMenuDivider)
              .height,
          AppTheme.menuDividerHeight,
        );

        final glyph = tester.widget<Icon>(
          find.byIcon(Icons.calendar_view_month_outlined),
        );
        expect(glyph.size, AppTheme.menuIconSize);
        expect(glyph.color, scheme.onSurfaceVariant);
        for (final check in tester.widgetList<Icon>(
          find.byIcon(Icons.check_rounded),
        )) {
          expect(check.size, AppTheme.menuIconSize);
          expect(check.color, scheme.primary);
        }

        final label = find.text('Overview');
        final style = DefaultTextStyle.of(
          tester.element(label),
        ).style.merge(tester.widget<Text>(label).style);
        expect(style.fontSize, AppTheme.menuLabelSize);
        expect(style.fontWeight, FontWeight.w400);
        expect(style.color, scheme.onSurface);
      });
    }

    testWidgets('at text scale 2.0 a long label wraps instead of being cut '
        'off, and its row grows', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        host(
          title: const Text('Calendar'),
          actions: [
            CalendarOverflowMenu(
              onAlerts: () {},
              onCategories: () {},
              onExport: () {},
              onGuide: () {},
              onSettings: () {},
            ),
          ],
        ),
      );
      await open(tester, more);
      expect(tester.takeException(), isNull);

      final label = find.text('Export events (.ics)');
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: label, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: 'nothing cut off');
      expect(
        paragraph.size.height,
        greaterThan(paragraph.getFullHeightForCaret(TextPosition(offset: 0))),
        reason: 'the label wrapped onto more than one line',
      );
      final row = find.ancestor(
        of: label,
        matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
      );
      expect(tester.getSize(row).height, greaterThan(AppTheme.menuItemHeight));
      expect(tester.getSize(row).width, AppTheme.menuMaxWidth);
    });

    testWidgets('a German ⋮ grows past 236 but never past 280', (tester) async {
      await tester.pumpWidget(
        host(
          locale: const Locale('de'),
          title: const Text('Kalender'),
          actions: [
            CalendarOverflowMenu(
              onAlerts: () {},
              onCategories: () {},
              onExport: () {},
              onGuide: () {},
              onSettings: () {},
            ),
          ],
        ),
      );
      await open(tester, more);
      expect(tester.takeException(), isNull);
      final width = tester
          .getSize(find.byWidgetPredicate((w) => w is PopupMenuItem).first)
          .width;
      expect(width, greaterThan(AppTheme.menuWidth));
      expect(width, lessThanOrEqualTo(AppTheme.menuMaxWidth));
    });

    for (final locale in const [Locale('de'), Locale('ro')]) {
      testWidgets('the view menu with four pages and three formats fits a '
          '360 × 780 screen at text scale 2.0 (${locale.languageCode})', (
        tester,
      ) async {
        const screen = Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = screen;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final picked = <CalendarFormat>[];
        await tester.pumpWidget(
          host(
            locale: locale,
            title: CalendarViewMenu(
              page: CalendarViewPage.calendar,
              onPageSelected: (_) {},
              format: CalendarFormat.month,
              onFormatSelected: picked.add,
            ),
          ),
        );
        await open(tester, title);
        expect(tester.takeException(), isNull);

        final items = find.byWidgetPredicate((w) => w is PopupMenuItem);
        expect(items, findsNWidgets(7));
        final rects = [
          for (final element in items.evaluate())
            tester.getRect(find.byWidget(element.widget)),
        ];
        for (final (i, rect) in rects.indexed) {
          expect(rect.left, greaterThanOrEqualTo(0), reason: 'row $i');
          expect(rect.top, greaterThanOrEqualTo(0), reason: 'row $i');
          expect(rect.right, lessThanOrEqualTo(screen.width), reason: 'row $i');
          expect(
            rect.bottom,
            lessThanOrEqualTo(screen.height),
            reason: 'row $i',
          );
          // The app's menus draw 44 dp rows (the mock's geometry), so the
          // floor a row keeps at 2.0 is that height, not Material's 48.
          expect(
            rect.height,
            greaterThanOrEqualTo(AppTheme.menuItemHeight),
            reason: 'row $i',
          );
        }
        expect(
          rects.last.contains(tester.getCenter(weekRow)),
          isTrue,
          reason: 'Week is the last row',
        );

        await tester.tap(weekRow);
        await tester.pumpAndSettle();
        expect(picked, [CalendarFormat.week]);
      });
    }
  });

  group('linked pages (docs/calendar-linked-views-roadmap.md §10.4)', () {
    late final linkedViewsRow = find.bySemanticsIdentifier(
      SemanticsIds.calendarViewLinkedViews,
    );
    final items = find.byWidgetPredicate((w) => w is PopupMenuItem);

    setUp(CalendarLinks.resetConfiguration);
    tearDown(CalendarLinks.resetConfiguration);

    Widget linkedTitle({
      CalendarViewPage page = CalendarViewPage.calendar,
      CalendarViewLinks Function()? links,
      VoidCallback? onLinkedViews,
      bool opensLinkedViews = true,
      ValueChanged<CalendarViewPage>? onPage,
    }) {
      final grid = page == CalendarViewPage.calendar;
      return CalendarViewMenu(
        page: page,
        onPageSelected: onPage ?? (_) {},
        format: grid ? CalendarFormat.month : null,
        onFormatSelected: grid ? (_) {} : null,
        links: links,
        onLinkedViews: opensLinkedViews ? onLinkedViews ?? () {} : null,
      );
    }

    /// Each row of the open menu as a screen reader and a flow meet it:
    /// id, label, caption, checked and enabled, in order.
    List<(String?, String, String?, bool, bool)> menuRows(
      WidgetTester tester,
    ) => [
      for (final row in tester.widgetList<FormMenuItemRow>(
        find.byType(FormMenuItemRow),
      ))
        (row.identifier, row.label, row.caption, row.checked, row.enabled),
    ];

    FormMenuItemRow rowOf(WidgetTester tester, String id) =>
        tester.widget<FormMenuItemRow>(
          find.byWidgetPredicate(
            (w) => w is FormMenuItemRow && w.identifier == id,
          ),
        );

    CalendarViewLinks linksOf(List<CalendarViewLink> links) =>
        CalendarViewLinks.of(links);

    Finder captionIn(Finder row, String caption) =>
        find.descendant(of: row, matching: find.text(caption));

    Finder anyCaption() => find.textContaining('Linked ·');

    Future<void> close(WidgetTester tester) async {
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();
    }

    for (final page in CalendarViewPage.values) {
      testWidgets('no link touching the page draws today\'s menu entry for '
          'entry (${page.name})', (tester) async {
        // A link between the two pages this one is not is stored, and
        // still leaves this page's menu as it was.
        final others = linksOf([
          if (page.index < CalendarViewPage.report.index)
            CalendarViewLink(
              CalendarViewPage.report,
              CalendarViewPage.checks,
              period: true,
            )
          else
            CalendarViewLink(
              CalendarViewPage.calendar,
              CalendarViewPage.overview,
              filters: true,
            ),
        ]);
        await tester.pumpWidget(host(title: linkedTitle(page: page)));
        await open(tester, title);
        final today = menuRows(tester);
        final types = [
          for (final element in items.evaluate())
            (element.widget as PopupMenuItem).child.runtimeType,
        ];
        final dividers = find.byType(PopupMenuDivider).evaluate().length;
        await close(tester);

        await tester.pumpWidget(
          host(
            title: linkedTitle(page: page, links: () => others),
          ),
        );
        await open(tester, title);
        expect(menuRows(tester), today);
        expect([
          for (final element in items.evaluate())
            (element.widget as PopupMenuItem).child.runtimeType,
        ], types);
        expect(find.byType(PopupMenuDivider), findsNWidgets(dividers));
        expect(linkedViewsRow, findsNothing);
        expect(anyCaption(), findsNothing);
      });
    }

    testWidgets('a filter link captions the other page with Filters; the '
        'current page stays plain', (tester) async {
      await tester.pumpWidget(
        host(
          title: linkedTitle(
            page: CalendarViewPage.overview,
            links: () => linksOf([
              CalendarViewLink(
                CalendarViewPage.calendar,
                CalendarViewPage.overview,
                filters: true,
              ),
            ]),
          ),
        ),
      );
      await open(tester, title);
      expect(captionIn(calendarRow, 'Linked · Filters'), findsOneWidget);
      expect(anyCaption(), findsOneWidget);
      expect(linkedViewsRow, findsOneWidget);
    });

    testWidgets('a period link captions with Period, both parts with both', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          title: linkedTitle(
            page: CalendarViewPage.report,
            links: () => linksOf([
              CalendarViewLink(
                CalendarViewPage.report,
                CalendarViewPage.checks,
                period: true,
              ),
              CalendarViewLink(
                CalendarViewPage.overview,
                CalendarViewPage.report,
                filters: true,
                period: true,
              ),
            ]),
          ),
        ),
      );
      await open(tester, title);
      expect(captionIn(checksRow, 'Linked · Period'), findsOneWidget);
      expect(
        captionIn(overviewRow, 'Linked · Filters · Period'),
        findsOneWidget,
      );
      // The Overview shares a period with Checks through the Report, so on
      // the Report it is Checks' row that says Period, and the Calendar,
      // joined to nobody, is plain.
      expect(anyCaption(), findsNWidgets(2));
      expect(rowOf(tester, SemanticsIds.calendarReportOpen).caption, isNull);
      expect(rowOf(tester, SemanticsIds.calendarViewCalendar).caption, isNull);
    });

    testWidgets('a period chain captions Checks: Calendar–Report and '
        'Report–Checks put Checks in the Calendar\'s period', (tester) async {
      await tester.pumpWidget(
        host(
          title: linkedTitle(
            links: () => linksOf([
              CalendarViewLink(
                CalendarViewPage.calendar,
                CalendarViewPage.report,
                period: true,
              ),
              CalendarViewLink(
                CalendarViewPage.report,
                CalendarViewPage.checks,
                period: true,
              ),
            ]),
          ),
        ),
      );
      await open(tester, title);
      expect(captionIn(checksRow, 'Linked · Period'), findsOneWidget);
      expect(captionIn(reportRow, 'Linked · Period'), findsOneWidget);
      expect(rowOf(tester, SemanticsIds.calendarOverviewOpen).caption, isNull);
    });

    testWidgets('a linked page with no way to Linked views draws its captions '
        'and no Linked views row', (tester) async {
      await tester.pumpWidget(
        host(
          title: linkedTitle(
            page: CalendarViewPage.overview,
            opensLinkedViews: false,
            links: () => linksOf([
              CalendarViewLink(
                CalendarViewPage.calendar,
                CalendarViewPage.overview,
                period: true,
              ),
            ]),
          ),
        ),
      );
      await open(tester, title);
      expect(captionIn(calendarRow, 'Linked · Period'), findsOneWidget);
      expect(linkedViewsRow, findsNothing);
      expect(find.byType(PopupMenuDivider), findsNothing);
    });

    for (final page in const [
      CalendarViewPage.overview,
      CalendarViewPage.checks,
    ]) {
      testWidgets('on ${page.name} the Linked views row ends the menu', (
        tester,
      ) async {
        await tester.pumpWidget(
          host(
            title: linkedTitle(
              page: page,
              links: () => linksOf([
                CalendarViewLink(
                  CalendarViewPage.overview,
                  CalendarViewPage.checks,
                  period: true,
                ),
              ]),
            ),
          ),
        );
        await open(tester, title);
        expect(menuRows(tester).last.$1, SemanticsIds.calendarViewLinkedViews);
        final last = tester.getRect(
          find.byWidget(items.evaluate().last.widget),
        );
        expect(last.contains(tester.getCenter(linkedViewsRow)), isTrue);
      });
    }

    testWidgets('the guide\'s bar draws no caption and no Linked views row '
        'while links are stored', (tester) async {
      final links = linksOf([
        CalendarViewLink(
          CalendarViewPage.calendar,
          CalendarViewPage.overview,
          filters: true,
          period: true,
        ),
      ]);
      CalendarLinks.configure(links);
      expect(CalendarLinks.links, links);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            appBar: GuideCalendarBar(
              page: CalendarViewPage.calendar,
              onPageSelected: (_) {},
              format: CalendarFormat.month,
              onFormatSelected: (_) {},
              actions: const [],
              backgroundColor: Colors.white,
            ),
          ),
        ),
      );
      await open(tester, title);
      expect(overviewRow, findsOneWidget);
      expect(anyCaption(), findsNothing);
      expect(linkedViewsRow, findsNothing);
    });

    testWidgets('a chain counts: with Calendar–Overview and Overview–Report '
        'sharing the period, the Report is captioned on the Calendar', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          title: linkedTitle(
            links: () => linksOf([
              CalendarViewLink(
                CalendarViewPage.calendar,
                CalendarViewPage.overview,
                period: true,
              ),
              CalendarViewLink(
                CalendarViewPage.overview,
                CalendarViewPage.report,
                period: true,
              ),
            ]),
          ),
        ),
      );
      await open(tester, title);
      expect(captionIn(overviewRow, 'Linked · Period'), findsOneWidget);
      expect(captionIn(reportRow, 'Linked · Period'), findsOneWidget);
      expect(
        anyCaption(),
        findsNWidgets(2),
        reason:
            'Checks and the Calendar '
            'stay plain',
      );
    });

    testWidgets('on the Calendar Linked views sits between the pages and the '
        'formats, each group behind its divider', (tester) async {
      await tester.pumpWidget(
        host(
          title: linkedTitle(
            links: () => linksOf([
              CalendarViewLink(
                CalendarViewPage.calendar,
                CalendarViewPage.checks,
                period: true,
              ),
            ]),
          ),
        ),
      );
      await open(tester, title);
      expect(find.byType(PopupMenuDivider), findsNWidgets(2));
      final row = tester.getRect(linkedViewsRow);
      expect(row.top, greaterThan(tester.getRect(checksRow).bottom));
      expect(row.bottom, lessThan(tester.getRect(monthRow).top));
      expect(
        find.descendant(
          of: linkedViewsRow,
          matching: find.byIcon(Icons.link_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text('Linked views'), findsOneWidget);
    });

    testWidgets('Linked views calls its callback, never onPageSelected', (
      tester,
    ) async {
      var opened = 0;
      final picked = <CalendarViewPage>[];
      await tester.pumpWidget(
        host(
          title: linkedTitle(
            page: CalendarViewPage.checks,
            onPage: picked.add,
            onLinkedViews: () => opened++,
            links: () => linksOf([
              CalendarViewLink(
                CalendarViewPage.report,
                CalendarViewPage.checks,
                period: true,
              ),
            ]),
          ),
        ),
      );
      await open(tester, title);
      await tester.tap(linkedViewsRow);
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(picked, isEmpty);
      expect(linkedViewsRow, findsNothing, reason: 'the menu closed');
    });

    testWidgets('the menu reads the links as it opens, with no rebuild of the '
        'title between two opens', (tester) async {
      var stored = CalendarViewLinks.none;
      await tester.pumpWidget(
        host(
          title: linkedTitle(
            page: CalendarViewPage.overview,
            links: () => stored,
          ),
        ),
      );
      await open(tester, title);
      expect(linkedViewsRow, findsNothing);
      expect(anyCaption(), findsNothing);
      await close(tester);

      // What coming back from Linked views does: the stored links change
      // and nothing rebuilds the bar.
      stored = linksOf([
        CalendarViewLink(
          CalendarViewPage.overview,
          CalendarViewPage.report,
          filters: true,
        ),
      ]);
      await open(tester, title);
      expect(captionIn(reportRow, 'Linked · Filters'), findsOneWidget);
      expect(linkedViewsRow, findsOneWidget);
      await close(tester);

      stored = CalendarViewLinks.none;
      await open(tester, title);
      expect(linkedViewsRow, findsNothing, reason: 'decision D');
      expect(anyCaption(), findsNothing);
    });

    testWidgets('a linked title is the unlinked one: size, label, value, '
        'hint and no glyph', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(host(title: linkedTitle()));
      final size = tester.getSize(title);
      final data = dataOf(tester, title);

      await tester.pumpWidget(
        host(
          title: linkedTitle(
            links: () => linksOf([
              CalendarViewLink(
                CalendarViewPage.calendar,
                CalendarViewPage.overview,
                filters: true,
                period: true,
              ),
            ]),
          ),
        ),
      );
      final linked = dataOf(tester, title);
      expect(tester.getSize(title), size);
      expect(linked.label, data.label);
      expect(linked.value, data.value);
      expect(linked.hint, data.hint);
      expect(linked.tooltip, data.tooltip);
      expect(find.byIcon(Icons.link_rounded), findsNothing);
      handle.dispose();
    });

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      testWidgets('every page linked fits a 360-wide screen at text scale 2.0 '
          '(${locale.languageCode})', (tester) async {
        // Real glyphs: the test font's square ones wrap captions a phone's
        // Roboto keeps on one line, and the menu's height is measured here.
        await tester.runAsync(loadGoldenFonts);
        const screen = Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = screen;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          host(
            locale: locale,
            title: linkedTitle(
              links: () => linksOf([
                CalendarViewLink(
                  CalendarViewPage.calendar,
                  CalendarViewPage.overview,
                  filters: true,
                  period: true,
                ),
                CalendarViewLink(
                  CalendarViewPage.calendar,
                  CalendarViewPage.report,
                  period: true,
                ),
                CalendarViewLink(
                  CalendarViewPage.calendar,
                  CalendarViewPage.checks,
                  period: true,
                ),
              ]),
            ),
          ),
        );
        await open(tester, title);
        expect(tester.takeException(), isNull);
        expect(items, findsNWidgets(8));
        for (final element in items.evaluate()) {
          final rect = tester.getRect(find.byWidget(element.widget));
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(screen.width));
        }
        // The Calendar's menu is the longest: four captioned pages, Linked
        // views and the three formats. In German and Romanian at 2.0 it is
        // taller than the screen and scrolls; its last row ends on screen
        // once scrolled to.
        final last = find.byWidget(items.evaluate().last.widget);
        if (locale.languageCode == 'en') {
          expect(tester.getRect(last).bottom, lessThanOrEqualTo(screen.height));
        }
        await tester.ensureVisible(last);
        await tester.pumpAndSettle();
        expect(tester.getRect(last).bottom, lessThanOrEqualTo(screen.height));
        expect(tester.getRect(last).top, greaterThanOrEqualTo(0));
        for (final paragraph in tester.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.byType(FormMenuItemRow),
            matching: find.byType(RichText),
          ),
        )) {
          expect(paragraph.didExceedMaxLines, isFalse);
        }
      });
    }
  });
}
