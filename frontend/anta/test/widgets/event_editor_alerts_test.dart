import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/category_alert.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

import '../database/support/db_test_support.dart';
import 'support/alert_sheet_robot.dart';

/// The editor is a **draft** surface for alerts exactly as it is for skips:
/// nothing is written, the set rides the result, and the page dispatches it.
///
/// What the UI cannot show you, and what this pins: a new event carries no
/// alert unless the settings name a default to seed it from, and an existing
/// one reads the facade; the remove switch
/// is offered only where it can take effect — a one-time event with something
/// that rings — and is cleared on save wherever it cannot.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late MarkdownBarBloc barBloc;
  late AppDatabase settingsDb;

  final startDate = DateTime.utc(2026, 9, 20);

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_event_editor_alerts');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    await initializeDateFormatting('en');
  });

  tearDownAll(() async {
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    final barService = await MarkdownBarService.getInstance();
    barBloc = MarkdownBarBloc(barService: barService);
    SettingsService.reset();
    settingsDb = await openTestDatabase();
    SettingsService.forTesting(settingsDb);
  });

  tearDown(() async {
    await barBloc.close();
    EventAlerts.resetCache();
    SettingsService.reset();
    await settingsDb.close();
  });

  CalendarEvent eventOf({
    RecurrenceRule rule = const OneTimeRecurrence(),
    bool removeAfterAlert = false,
  }) => CalendarEvent(
    id: 'e1',
    title: 'Leg day',
    categoryId: 'gym',
    startDate: startDate,
    rule: rule,
    time: const EventTime(startMinute: 18 * 60),
    removeAfterAlert: removeAfterAlert,
  );

  Future<List<EventEditorResult?>> open(
    WidgetTester tester, {
    CalendarEvent? initial,
  }) async {
    final results = <EventEditorResult?>[];
    late BuildContext hostContext;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Builder(
          builder: (context) {
            hostContext = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );

    Navigator.of(hostContext)
        .push<EventEditorResult>(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              body: BlocProvider<MarkdownBarBloc>.value(
                value: barBloc,
                child: EventEditorSheet(
                  defaultDate: startDate,
                  initialEvent: initial,
                ),
              ),
            ),
          ),
        )
        .then(results.add);
    await tester.pumpAndSettle();
    return results;
  }

  /// Save is gated on a title, so a brand-new event has to be given one
  /// before anything about its alerts can be reported.
  Future<void> typeTitle(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).first, 'Leg day');
    await tester.pumpAndSettle();
  }

  Future<EventEditorSaved> saveAnd(
    WidgetTester tester,
    List<EventEditorResult?> results,
  ) async {
    final save = find.byType(FilledButton).first;
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    return results.single as EventEditorSaved;
  }

  // Alerts are opt-in: as the app ships, a new event carries none.
  testWidgets('a new event starts with no alert as shipped', (tester) async {
    final results = await open(tester);

    expect(find.text('On the day, 9:00 AM'), findsNothing);
    await typeTitle(tester);
    final saved = await saveAnd(tester, results);
    expect(saved.alerts, isEmpty);
  });

  // A brand-new event starts **all day** (`initialEvent == null` means no
  // time), so the seed it gets is the all-day default, not the timed one.
  testWidgets('a new event is seeded from the all-day default', (tester) async {
    await (await SettingsService.getInstance()).setAlertDefaultAllDay((
      mode: AlertMode.notify,
      daysBefore: 0,
      dayMinute: 9 * 60,
    ));

    final results = await open(tester);

    expect(find.text('On the day, 9:00 AM'), findsOneWidget);

    await typeTitle(tester);
    final saved = await saveAnd(tester, results);
    expect(saved.alerts, hasLength(1));
    expect(saved.alerts!.single.daysBefore, 0);
    expect(saved.alerts!.single.dayMinute, 9 * 60);
    expect(saved.alerts!.single.mode, AlertMode.notify);
  });

  testWidgets('a default of none seeds nothing', (tester) async {
    await (await SettingsService.getInstance()).setAlertDefaultAllDay(null);

    final results = await open(tester);

    expect(find.text('On the day, 9:00 AM'), findsNothing);
    await typeTitle(tester);
    final saved = await saveAnd(tester, results);
    expect(saved.alerts, isEmpty);
  });

  testWidgets('an existing event shows what the facade holds', (tester) async {
    EventAlerts.updateCache(
      byEvent: {
        'e1': List<EventAlert>.unmodifiable(const [
          EventAlert(
            id: 'a1',
            eventId: 'e1',
            mode: AlertMode.ring,
            offsetMinutes: 0,
          ),
        ]),
      },
    );

    final results = await open(tester, initial: eventOf());

    expect(find.text('At start'), findsOneWidget);
    expect(find.text('Alarm'), findsOneWidget);

    final saved = await saveAnd(tester, results);
    expect(saved.alerts!.single.id, 'a1');
  });

  testWidgets('the remove switch needs an alarm, and rides the event', (
    tester,
  ) async {
    final results = await open(tester, initial: eventOf());

    // Seeded with nothing that rings: no switch.
    expect(find.text('Remove after it rings'), findsNothing);

    EventAlerts.resetCache();
    await tester.ensureVisible(find.text('Add alert'));
    await tester.tap(find.text('Add alert'));
    await tester.pumpAndSettle();
    final alertSheet = AlertSheetRobot(tester);
    await alertSheet.chooseTier(AlertMode.ring);
    // The sheet confirms with a Done of its own while the form's Save sits
    // under it, so this one is addressed through the sheet that owns it.
    await alertSheet.save();

    final removeSwitch = find.text('Remove after it rings');
    await tester.ensureVisible(removeSwitch);
    expect(removeSwitch, findsOneWidget);
    await tester.tap(removeSwitch);
    await tester.pumpAndSettle();

    final saved = await saveAnd(tester, results);
    expect(saved.event.removeAfterAlert, isTrue);
    expect(saved.alerts!.where((a) => a.isAlarm), hasLength(1));
  });

  testWidgets('a reminder added beside an alarm leaves the removal armed', (
    tester,
  ) async {
    EventAlerts.updateCache(
      byEvent: {
        'e1': List<EventAlert>.unmodifiable(const [
          EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring),
        ]),
      },
    );

    final results = await open(
      tester,
      initial: eventOf(removeAfterAlert: true),
    );

    await tester.ensureVisible(find.text('Add alert'));
    await tester.tap(find.text('Add alert'));
    await tester.pumpAndSettle();
    // The new alert opens as a reminder, where the sheet's own remove switch
    // stands switched off. That says nothing about the alarm beside it: the
    // event's flag comes back as it went in.
    await AlertSheetRobot(tester).save();

    final saved = await saveAnd(tester, results);
    expect(saved.alerts, hasLength(2));
    expect(saved.event.removeAfterAlert, isTrue);
  });

  testWidgets('a recurring event never persists the removal flag', (
    tester,
  ) async {
    EventAlerts.updateCache(
      byEvent: {
        'e1': List<EventAlert>.unmodifiable(const [
          EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring),
        ]),
      },
    );

    final results = await open(
      tester,
      initial: eventOf(rule: const DailyRecurrence(), removeAfterAlert: true),
    );

    expect(find.text('Remove after it rings'), findsNothing);
    final saved = await saveAnd(tester, results);
    expect(saved.event.removeAfterAlert, isFalse);
  });

  testWidgets('removing the last alert clears the flag on save', (
    tester,
  ) async {
    EventAlerts.updateCache(
      byEvent: {
        'e1': List<EventAlert>.unmodifiable(const [
          EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring),
        ]),
      },
    );

    final results = await open(
      tester,
      initial: eventOf(removeAfterAlert: true),
    );

    await tester.ensureVisible(find.byTooltip('Remove alert'));
    await tester.tap(find.byTooltip('Remove alert'));
    await tester.pumpAndSettle();

    final saved = await saveAnd(tester, results);
    expect(saved.alerts, isEmpty);
    expect(saved.event.removeAfterAlert, isFalse);
  });

  testWidgets('the add chip disappears at the cap', (tester) async {
    EventAlerts.updateCache(
      byEvent: {
        'e1': List<EventAlert>.unmodifiable([
          for (var i = 0; i < kMaxAlertsPerEvent; i++)
            EventAlert(id: 'a$i', eventId: 'e1', offsetMinutes: (i + 1) * 5),
        ]),
      },
    );

    await open(tester, initial: eventOf());

    expect(find.text('Add alert'), findsNothing);
  });

  testWidgets('an all-day event is described in days', (tester) async {
    EventAlerts.updateCache(
      byEvent: {
        'e1': List<EventAlert>.unmodifiable(const [
          EventAlert(
            id: 'a1',
            eventId: 'e1',
            offsetMinutes: 10,
            daysBefore: 1,
            dayMinute: 9 * 60,
          ),
        ]),
      },
    );

    await open(
      tester,
      initial: CalendarEvent(
        id: 'e1',
        title: 'Birthday',
        categoryId: 'other',
        startDate: startDate,
        rule: const OneTimeRecurrence(),
      ),
    );

    expect(find.text('The day before, 9:00 AM'), findsOneWidget);
  });

  // v42: a category's alerts are shown on its events read-only, in the
  // event's own wording, beside the switch that opts the event out (D3).
  group('category alerts', () {
    const inheritedCaption = 'From Gym · Reminder';

    CalendarCategory category(String id, String name, int sortOrder) =>
        CalendarCategory(
          id: id,
          name: name,
          colorValue: 0xFF43A047,
          iconKey: 'event',
          sortOrder: sortOrder,
          isBuiltIn: false,
        );

    CategoryAlert categoryAlert(String id, String categoryId) => CategoryAlert(
      id: id,
      categoryId: categoryId,
      offsetMinutes: 30,
      daysBefore: 1,
      dayMinute: 9 * 60,
    );

    setUp(() {
      CalendarCategories.updateCache([
        category('gym', 'Gym', 0),
        category('party', 'Party', 1),
      ]);
      EventAlerts.updateCategoryCache(
        byCategory: {
          'gym': List<CategoryAlert>.unmodifiable([categoryAlert('c1', 'gym')]),
        },
      );
    });

    tearDown(() => CalendarCategories.updateCache(const []));

    Finder inheritedRows() => find.byWidgetPredicate(
      (w) => w is FormPickerRow && (w.caption?.startsWith('From ') ?? false),
    );

    Future<void> tapAndSettle(WidgetTester tester, Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    testWidgets('an inherited alert is a read row in the event\'s wording', (
      tester,
    ) async {
      await open(tester, initial: eventOf());

      expect(inheritedRows(), findsOneWidget);
      final row = tester.widget<FormPickerRow>(inheritedRows());
      // The timed event reads the timed offset, not the category's all-day
      // one.
      expect(row.label, '30 min before');
      expect(row.caption, inheritedCaption);
      expect(row.onTap, isNull);
      expect(row.trailingButton, isNull);
      expect(row.showChevron, isFalse);
      expect(find.text('Category alerts'), findsOneWidget);
    });

    testWidgets('an all-day event reads the all-day offset', (tester) async {
      await open(
        tester,
        initial: CalendarEvent(
          id: 'e1',
          title: 'Leg day',
          categoryId: 'gym',
          startDate: startDate,
          rule: const OneTimeRecurrence(),
        ),
      );

      expect(
        tester.widget<FormPickerRow>(inheritedRows()).label,
        'The day before, 9:00 AM',
      );
    });

    testWidgets('no switch while the category hands nothing down', (
      tester,
    ) async {
      EventAlerts.updateCategoryCache(byCategory: const {});
      await open(tester, initial: eventOf());

      expect(inheritedRows(), findsNothing);
      expect(find.text('Category alerts'), findsNothing);
    });

    testWidgets('Add alert counts the event\'s own alerts only', (
      tester,
    ) async {
      EventAlerts.updateCache(
        byEvent: {
          'e1': List<EventAlert>.unmodifiable([
            for (var i = 0; i < kMaxAlertsPerEvent - 1; i++)
              EventAlert(id: 'a$i', eventId: 'e1', offsetMinutes: (i + 1) * 5),
          ]),
        },
      );
      await open(tester, initial: eventOf());

      expect(inheritedRows(), findsOneWidget);
      expect(find.text('Add alert'), findsOneWidget);
    });

    testWidgets('switching it off dims the rows where they stand, rides the '
        'event and is never saved as an own alert', (tester) async {
      final results = await open(tester, initial: eventOf());
      await tester.ensureVisible(find.text('Category alerts'));
      await tester.pumpAndSettle();
      final before = tester.getRect(inheritedRows());

      await tapAndSettle(tester, find.text('Category alerts'));
      expect(inheritedRows(), findsOneWidget);
      expect(tester.widget<FormPickerRow>(inheritedRows()).enabled, isFalse);
      expect(tester.getRect(inheritedRows()), before);

      await tapAndSettle(tester, find.text('Category alerts'));
      expect(tester.widget<FormPickerRow>(inheritedRows()).enabled, isTrue);
      await tapAndSettle(tester, find.text('Category alerts'));

      final saved = await saveAnd(tester, results);
      expect(saved.event.categoryAlerts, isFalse);
      expect(saved.alerts, isEmpty);
    });

    testWidgets('an opted-out event opens with the rows dimmed and saves '
        'its flag back on', (tester) async {
      final results = await open(
        tester,
        initial: eventOf().copyWith(categoryAlerts: false),
      );

      expect(tester.widget<FormPickerRow>(inheritedRows()).enabled, isFalse);
      await tapAndSettle(tester, find.text('Category alerts'));
      expect(tester.widget<FormPickerRow>(inheritedRows()).enabled, isTrue);

      final saved = await saveAnd(tester, results);
      expect(saved.event.categoryAlerts, isTrue);
    });

    testWidgets('a new event saved with the switch off carries the opt-out', (
      tester,
    ) async {
      final results = await open(tester);
      await typeTitle(tester);
      await tapAndSettle(
        tester,
        find.bySemanticsIdentifier(SemanticsIds.eventCategory),
      );
      await tapAndSettle(
        tester,
        find.bySemanticsIdentifier(SemanticsIds.categoryPickRow('gym')),
      );
      expect(inheritedRows(), findsOneWidget);

      await tapAndSettle(tester, find.text('Category alerts'));
      final saved = await saveAnd(tester, results);

      expect(saved.event.categoryId, 'gym');
      expect(saved.event.categoryAlerts, isFalse);
      expect(saved.alerts, isEmpty);
    });

    testWidgets('toggling All day re-describes the inherited rows', (
      tester,
    ) async {
      await open(tester, initial: eventOf());
      expect(
        tester.widget<FormPickerRow>(inheritedRows()).label,
        '30 min before',
      );

      await tapAndSettle(
        tester,
        find.bySemanticsIdentifier(SemanticsIds.eventAllDay),
      );

      expect(
        tester.widget<FormPickerRow>(inheritedRows()).label,
        'The day before, 9:00 AM',
      );
    });

    testWidgets('an alert the category paused is not listed on its events', (
      tester,
    ) async {
      EventAlerts.updateCategoryCache(
        byCategory: {
          'gym': List<CategoryAlert>.unmodifiable([
            categoryAlert('c1', 'gym'),
            categoryAlert('c2', 'gym').copyWith(enabled: false),
          ]),
        },
      );
      await open(tester, initial: eventOf());

      expect(inheritedRows(), findsOneWidget);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.eventInheritedAlert(0)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.eventInheritedAlert(1)),
        findsNothing,
      );
    });

    testWidgets('a category whose every alert is paused offers no switch', (
      tester,
    ) async {
      EventAlerts.updateCategoryCache(
        byCategory: {
          'gym': List<CategoryAlert>.unmodifiable([
            categoryAlert('c1', 'gym').copyWith(enabled: false),
          ]),
        },
      );
      await open(tester, initial: eventOf());

      expect(inheritedRows(), findsNothing);
      expect(find.text('Category alerts'), findsNothing);
    });

    testWidgets('the switch makes the form dirty', (tester) async {
      final results = await open(tester, initial: eventOf());

      await tapAndSettle(tester, find.text('Category alerts'));
      await tapAndSettle(tester, find.byTooltip('Cancel'));

      expect(find.text('Discard changes'), findsOneWidget);
      await tapAndSettle(tester, find.text('Discard changes'));
      expect(results.single, isNull);
    });

    testWidgets('an inherited alarm never offers remove-after', (tester) async {
      EventAlerts.updateCategoryCache(
        byCategory: {
          'gym': List<CategoryAlert>.unmodifiable([
            categoryAlert('c1', 'gym').copyWith(mode: AlertMode.ring),
          ]),
        },
      );
      await open(tester, initial: eventOf());

      expect(inheritedRows(), findsOneWidget);
      expect(find.text('Remove after it rings'), findsNothing);
    });

    testWidgets('a category pick re-reads the inherited rows', (tester) async {
      await open(tester, initial: eventOf());
      expect(inheritedRows(), findsOneWidget);

      await tapAndSettle(
        tester,
        find.bySemanticsIdentifier(SemanticsIds.eventCategory),
      );
      await tapAndSettle(
        tester,
        find.bySemanticsIdentifier(SemanticsIds.categoryPickRow('party')),
      );

      expect(inheritedRows(), findsNothing);
      expect(find.text('Category alerts'), findsNothing);
    });
  });
}
