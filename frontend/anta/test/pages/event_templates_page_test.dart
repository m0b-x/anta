import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/event_template.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/event_templates_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/event_template_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/event_avatar.dart';
import 'package:anta/widgets/settings_panel.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import '../widgets/support/pane_guidelines.dart';
import '../widgets/support/shell_harness.dart';
import '../widgets/support/template_form_robot.dart';

/// The templates page on the phone, as it was, and in the pane of the Mac's
/// Settings (§8 of `docs/macos-counters-charts-spec.md`): cards that open in the
/// panel, a right-click, Add in the header, and a list that follows what is
/// written beneath it. The form has a suite of its own.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final l10n = AppLocalizationsEn();
  late AppDatabase db;
  late EventTemplateService service;
  late ShellHarness shell;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  setUp(() async {
    SettingsPanelRoute.forgetLastLeft();
    EventTemplateService.reset();
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    service = await EventTemplateService.forTesting(db);
    shell = ShellHarness();
  });

  tearDown(() async {
    EventTemplateService.reset();
    SettingsService.reset();
    await db.close();
  });

  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  Finder row(EventTemplate template) =>
      id(SemanticsIds.templateRow(template.id));
  Finder inPage(Finder matching) =>
      find.descendant(of: find.byType(EventTemplatesPage), matching: matching);

  /// The page's own, apart from the shell's beneath, which has nothing open.
  final empty = inPage(find.byType(ColumnEmptyState));
  Finder panel() => id(SemanticsIds.settingsPanel);

  /// The service reads a database, which answers in real time alone.
  Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<EventTemplate> template(
    WidgetTester tester,
    String name, {
    RecurrenceRule rule = const OneTimeRecurrence(),
  }) async => (await tester.runAsync(
    () => service.create(
      EventTemplate(id: '', name: name, categoryId: 'gym', rule: rule),
    ),
  ))!;

  Future<void> openPane(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    ThemeData? theme,
  }) async {
    useMacLayout(tester, surface: surface);
    await tester.pumpWidget(
      shell.app(
        theme: theme,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    );
    unawaited(
      shell.open(
        const NavDestination(NavDestinationKind.calendarSettings),
        page: const StubPage('calendar settings'),
      ),
    );
    await settle(tester);
    unawaited(
      AppNavigator.toEventTemplates(
        tester.element(find.text('page calendar settings')),
      ),
    );
    await settle(tester);
    expect(find.byType(EventTemplatesPage), findsOneWidget);
  }

  Future<void> rightClick(WidgetTester tester, Finder of) async {
    await tester.tap(of, buttons: kSecondaryButton);
    await settle(tester, rounds: 6);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, rounds: 3);
  }

  group('on the phone', () {
    Future<void> pumpPhone(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const EventTemplatesPage(),
        ),
      );
      await settle(tester, rounds: 3);
    }

    testWidgets('each template is a card over a floating button, and a '
        'secondary press opens nothing', (tester) async {
      await template(tester, 'Push day');
      await pumpPhone(tester);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.widgetWithText(Card, 'Push day'), findsOneWidget);
      expect(find.byType(ContentRowShell), findsNothing);
      await rightClick(tester, find.text('Push day'));
      expect(find.text(l10n.edit), findsNothing);
    });

    testWidgets('the bin asks, and a yes deletes', (tester) async {
      await template(tester, 'Push day');
      await pumpPhone(tester);
      await tester.tap(id(SemanticsIds.templateDelete(0)));
      await settle(tester, rounds: 6);
      expect(find.text(l10n.deleteTemplateConfirm('Push day')), findsOneWidget);
      await tester.tap(find.text(l10n.delete));
      await settle(tester);
      expect(service.templates, isEmpty);
      expect(find.text(l10n.noEventTemplates), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });
  });

  group('in the Mac\'s Settings', () {
    testWidgets('a template is a card of 50 with its avatar, its two lines '
        'and the bin, and Add is the header\'s', (tester) async {
      final push = await template(
        tester,
        'Push day',
        rule: const WeeklyRecurrence(weekdays: {DateTime.monday}, interval: 1),
      );
      await template(tester, 'Leg day');
      await openPane(tester);

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byType(Card), findsNothing);
      expect(find.byType(ContentRowShell), findsNWidgets(2));
      expect(tester.getSize(row(push)).height, RowMetrics.twoLineMinHeight);
      expect(
        tester.getSize(
          find.descendant(of: row(push), matching: find.byType(EventAvatar)),
        ),
        const Size.square(30),
      );
      expect(
        tester.getSize(id(SemanticsIds.templateDelete(0))),
        const Size.square(28),
      );
      expect(
        tester.getSemantics(row(push)).getSemanticsData().label,
        allOf(startsWith('Push day\n'), contains(l10n.eventAllDay)),
      );

      final add = tester.getRect(id(SemanticsIds.templatesCreate));
      expect(
        tester.getRect(panel()).right - add.right,
        ShellMetrics.paneHeaderEnd,
      );
      expect(find.byTooltip(l10n.createTemplate), findsOneWidget);
      await leave(tester);
    });

    testWidgets(
      'Add opens the form over Settings, and its template is listed',
      (tester) async {
        await openPane(tester);
        expect(
          find.descendant(
            of: empty,
            matching: find.text(l10n.noEventTemplates),
          ),
          findsOneWidget,
        );
        expect(find.text(l10n.noEventTemplatesDesc), findsOneWidget);

        await tester.tap(id(SemanticsIds.templatesCreate));
        await settle(tester);
        final form = TemplateFormRobot(tester);
        expect(form.isOpen, isTrue);
        expect(find.byType(EventTemplatesPage), findsOneWidget);
        await tester.enterText(
          find.descendant(
            of: id(SemanticsIds.templateName),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          'Push day',
        );
        await tester.pump();
        await tester.tap(id(SemanticsIds.templateSave));
        await settle(tester);
        expect(form.isOpen, isFalse);
        expect(row(service.templates.single), findsOneWidget);
        expect(empty, findsNothing);
        await leave(tester);
      },
    );

    testWidgets('a click opens the template, and the row has what was saved', (
      tester,
    ) async {
      final push = await template(tester, 'Push day');
      await openPane(tester);
      await tester.tap(row(push));
      await settle(tester);
      final form = TemplateFormRobot(tester);
      expect(form.name, 'Push day');
      await tester.enterText(
        find.descendant(
          of: id(SemanticsIds.templateName),
          matching: find.byType(EditableText),
          matchRoot: true,
        ),
        'Pull day',
      );
      await tester.pump();
      await tester.tap(id(SemanticsIds.templateSave));
      await settle(tester);
      expect(service.templates.single.name, 'Pull day');
      expect(
        find.descendant(of: row(push), matching: find.text('Pull day')),
        findsOneWidget,
      );
      await leave(tester);
    });

    testWidgets('a right-click has Edit and Delete at the pointer: Delete '
        'asks, a no keeps the template and a yes takes it', (tester) async {
      final push = await template(tester, 'Push day');
      await openPane(tester);

      await rightClick(tester, row(push));
      expect(id(SemanticsIds.templateMenuDelete), findsOneWidget);
      expect(
        tester
            .getRect(id(SemanticsIds.templateMenuEdit))
            .inflate(AppTheme.menuWidth)
            .contains(tester.getCenter(row(push))),
        isTrue,
      );
      await tester.tap(id(SemanticsIds.templateMenuEdit));
      await settle(tester);
      expect(TemplateFormRobot(tester).name, 'Push day');
      await tester.tap(id(SemanticsIds.templateClose));
      await settle(tester);

      for (final answer in [l10n.cancel, l10n.delete]) {
        await rightClick(tester, row(push));
        await tester.tap(id(SemanticsIds.templateMenuDelete));
        await settle(tester);
        expect(
          find.text(l10n.deleteTemplateConfirm('Push day')),
          findsOneWidget,
        );
        await tester.tap(find.text(answer).last);
        await settle(tester);
        expect(service.templates, answer == l10n.cancel ? [push] : isEmpty);
      }
      expect(row(push), findsNothing);
      await tester.pump(const Duration(seconds: 10));
      await leave(tester);
    });

    testWidgets('what a pull wrote under an open menu counts: the changed '
        'template is the one that opens, and one that went opens nothing', (
      tester,
    ) async {
      final push = await template(tester, 'Push day');
      await openPane(tester);

      await rightClick(tester, row(push));
      await tester.runAsync(() async {
        await service.updateTemplate(push.copyWith(name: 'Pull day'));
        await EventTemplateService.refreshAfterSync();
      });
      await settle(tester, rounds: 3);
      await tester.tap(id(SemanticsIds.templateMenuEdit));
      await settle(tester);
      expect(TemplateFormRobot(tester).name, 'Pull day');
      await tester.tap(id(SemanticsIds.templateClose));
      await settle(tester);

      await rightClick(tester, row(push));
      await tester.runAsync(() async {
        await db.eventTemplateDao.softDeleteById(push.id);
        await EventTemplateService.refreshAfterSync();
      });
      await settle(tester, rounds: 3);
      await tester.tap(id(SemanticsIds.templateMenuDelete));
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(empty, findsOneWidget);
      await leave(tester);
    });

    testWidgets('is redrawn for a pull, a restore and another database', (
      tester,
    ) async {
      final push = await template(tester, 'Push day');
      await openPane(tester);

      await tester.runAsync(() async {
        await db.eventTemplateDao.softDeleteById(push.id);
        await EventTemplateService.refreshAfterSync();
      });
      await settle(tester, rounds: 3);
      expect(row(push), findsNothing);

      await tester.runAsync(
        () => service.importData([
          {'id': 'restored', 'name': 'Leg day', 'category': 'gym'},
        ]),
      );
      await settle(tester, rounds: 3);
      expect(id(SemanticsIds.templateRow('restored')), findsOneWidget);

      final other = (await tester.runAsync(openTestDatabase))!;
      addTearDown(other.close);
      await tester.runAsync(() async {
        EventTemplateService.reset();
        await EventTemplateService.forTesting(other);
      });
      await settle(tester, rounds: 3);
      expect(empty, findsOneWidget);
      await leave(tester);
    });

    testWidgets('the keys alone open a template and its bin', (tester) async {
      await template(tester, 'Push day');
      await openPane(tester);

      Future<void> tabTo(Finder of) async {
        for (var i = 0; i < 40; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final focused = FocusManager.instance.primaryFocus?.context;
          final around = of.evaluate().toSet();
          var isIn = around.contains(focused);
          focused?.visitAncestorElements((element) {
            isIn = isIn || around.contains(element);
            return !isIn;
          });
          if (isIn) return;
        }
        fail('Tab never came to $of');
      }

      await tabTo(row(service.templates.single));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(TemplateFormRobot(tester).isOpen, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(TemplateFormRobot(tester).isOpen, isFalse);
      expect(panel(), findsOneWidget);

      await tabTo(id(SemanticsIds.templateDelete(0)));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await settle(tester);
      expect(find.text(l10n.deleteTemplateConfirm('Push day')), findsOneWidget);
      await leave(tester);
    });

    for (final (locale, isDark) in [
      ('en', true),
      ('de', false),
      ('ro', true),
    ]) {
      testWidgets('$locale at 2.0 in 700 × 480, ${isDark ? 'dark' : 'light'}: '
          'nothing overflows, filled and empty', (tester) async {
        final semantics = tester.ensureSemantics();
        final long = await template(
          tester,
          'A very long name of a template that does not fit in the pane',
          rule: const WeeklyRecurrence(
            weekdays: {DateTime.monday, DateTime.thursday, DateTime.sunday},
            interval: 2,
          ),
        );
        await openPane(
          tester,
          surface: const Size(700, 480),
          locale: Locale(locale),
          textScale: 2,
          theme: isDark ? AppTheme.dark() : AppTheme.light(),
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(row(long)).height,
          greaterThan(RowMetrics.twoLineMinHeight),
        );
        await expectPaneGuidelines(
          tester,
          inPage(find.byType(Scrollable)).first,
        );

        await tester.runAsync(() async {
          await db.eventTemplateDao.softDeleteById(long.id);
          await EventTemplateService.refreshAfterSync();
        });
        await settle(tester, rounds: 3);
        expect(empty, findsOneWidget);
        expect(tester.takeException(), isNull);
        await leave(tester);
        semantics.dispose();
      });
    }
  });
}
