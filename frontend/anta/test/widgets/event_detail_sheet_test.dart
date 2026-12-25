import 'dart:ui' show Tristate;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/category_profiles.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/event_skips.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart' show AppDatabase;
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/category_alert.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/alert_gateway.dart';
import 'package:anta/services/alert_scheduler.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/event_skip_service.dart';
import 'package:anta/services/event_time_formatter.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/event_detail_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

import '../database/support/db_test_support.dart';
import '../support/fake_alert_delivery.dart';

/// The detail sheet in the editor's language (2026-09-26): the chrome, the
/// read rule (a row exists only while it carries a fact), the WHEN values,
/// the presence chips, Skip this day, the alert rows, the linked note's three
/// states, and the layout under German at text scale 2.0 on a small phone.
/// Behaviour the older suites pin — ticks, the quick edit, wiki links, the
/// Dates row — stays there.
void main() {
  final now = DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  DateTime offset(int days) => today.add(Duration(days: days));

  const everyDay = WeeklyRecurrence(weekdays: {1, 2, 3, 4, 5, 6, 7});

  CalendarEvent event({
    RecurrenceRule rule = const OneTimeRecurrence(),
    DateTime? startDate,
    DateTime? endDate,
    EventTime? time,
    String? description,
    String? noteId,
    int priority = kDefaultEventPriority,
    bool tracksPresence = false,
    bool removeAfterAlert = false,
    String title = 'Leg day',
  }) => CalendarEvent(
    id: 'e1',
    title: title,
    categoryId: 'gym',
    startDate: startDate ?? today,
    endDate: endDate,
    rule: rule,
    time: time,
    description: description,
    noteId: noteId,
    priority: priority,
    tracksPresence: tracksPresence,
    removeAfterAlert: removeAfterAlert,
  );

  tearDown(() {
    EventAlerts.resetCache();
    EventSkips.resetCache();
  });

  /// Opens the sheet and records the action it pops with.
  Future<List<EventDetailAction?>> openSheet(
    WidgetTester tester,
    CalendarEvent subject, {
    DateTime? day,
    Locale locale = const Locale('en'),
    Size size = const Size(412, 1800),
    double textScale = 1,
    bool use24HourFormat = true,
    void Function(DateTime day, bool missed)? onPresenceChanged,
    void Function(DateTime day, bool cancelled, {PresenceStatus? restore})?
    onCancelChanged,
    Future<String?> Function(String noteId)? resolveNoteTitle,
    EffectiveProfile Function(CalendarEvent event)? profileOf,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    final actions = <EventDetailAction?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          // A 24-hour clock, so the Time row's expectations read as the
          // neutral strings the rest of the calendar prints.
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            alwaysUse24HourFormat: use24HourFormat,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                actions.add(
                  await EventDetailSheet.show(
                    context,
                    event: subject,
                    day: day ?? today,
                    onPresenceChanged: onPresenceChanged,
                    onCancelChanged: onCancelChanged,
                    resolveNoteTitle: resolveNoteTitle,
                    profileOf: profileOf,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return actions;
  }

  AppLocalizations l10nOf(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(EventDetailSheet)))!;

  SemanticsData dataOf(WidgetTester tester, String id) =>
      tester.getSemantics(find.bySemanticsIdentifier(id)).getSemanticsData();

  group('chrome', () {
    testWidgets('close pops null, Edit pops edit, and Edit is a text button', (
      tester,
    ) async {
      final actions = await openSheet(tester, event());
      expect(find.byType(FilledButton), findsNothing);
      expect(find.widgetWithText(TextButton, 'Edit'), findsOneWidget);
      expect(find.byType(FormSheetHandle), findsOneWidget);
      expect(find.byType(FormSheetHeader), findsOneWidget);

      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.eventDetailEdit),
      );
      await tester.pumpAndSettle();
      expect(actions, [EventDetailAction.edit]);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.eventDetailClose),
      );
      await tester.pumpAndSettle();
      expect(actions, [EventDetailAction.edit, null]);
    });

    testWidgets('the barrier pops null and the sheet is as tall as its '
        'content', (tester) async {
      final actions = await openSheet(tester, event());
      final sheet = tester.getRect(find.byType(EventDetailSheet));
      expect(sheet.top, greaterThan(600), reason: 'a one-time event is short');
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(actions, [null]);
    });

    testWidgets('the title row shows the title and the category', (
      tester,
    ) async {
      await openSheet(tester, event());
      expect(find.text('Leg day'), findsOneWidget);
      // A bare test has no category facade, so the caption is whatever the
      // resolver falls back to — the same call the sheet makes.
      final category = CalendarCategories.resolve('gym');
      expect(
        find.text(CalendarCategories.labelOf(category, l10nOf(tester))),
        findsOneWidget,
      );
    });
  });

  group('the read rule', () {
    testWidgets('a one-time event with defaults has WHEN and nothing else', (
      tester,
    ) async {
      await openSheet(tester, event());
      expect(find.text('WHEN'), findsOneWidget);
      expect(find.text('OCCURRENCES'), findsNothing);
      expect(find.text('ALERTS'), findsNothing);
      expect(find.text('DETAILS'), findsNothing);
      expect(find.text('Priority'), findsNothing);
      expect(find.text('Linked note'), findsNothing);
      expect(find.text('Repeat'), findsNothing);
      expect(find.text('Skip this day'), findsNothing);
      expect(find.text('Presence'), findsNothing);
    });

    testWidgets('a non-default priority brings DETAILS', (tester) async {
      await openSheet(tester, event(priority: 1));
      expect(find.text('DETAILS'), findsOneWidget);
      expect(find.text('Priority'), findsOneWidget);
      expect(find.text('Highest'), findsOneWidget);
    });
  });

  group('WHEN', () {
    testWidgets('an all-day event reads All day under Time', (tester) async {
      await openSheet(tester, event());
      expect(find.text('Time'), findsOneWidget);
      expect(find.text('All day'), findsOneWidget);
      expect(find.text('Date'), findsOneWidget);
    });

    testWidgets('a timed event reads its range and its duration', (
      tester,
    ) async {
      await openSheet(
        tester,
        event(time: const EventTime(startMinute: 18 * 60, durationMinutes: 75)),
      );
      final duration = EventTimeFormatter.formatDuration(75, l10nOf(tester));
      expect(find.text('18:00 – 19:15 · $duration'), findsOneWidget);
    });

    testWidgets('a start without an end reads the start alone', (tester) async {
      await openSheet(tester, event(time: const EventTime(startMinute: 450)));
      expect(find.text('07:30'), findsOneWidget);
    });

    testWidgets('Repeat carries the end date, and Start date shows only when '
        'it differs from the opened day', (tester) async {
      await openSheet(
        tester,
        event(rule: everyDay, startDate: offset(-7), endDate: offset(30)),
      );
      expect(find.text('Repeat'), findsOneWidget);
      expect(find.textContaining('until'), findsOneWidget);
      expect(find.text('Start date'), findsOneWidget);
      expect(find.text('Next occurrence'), findsOneWidget);
    });

    testWidgets('opened on the series start, there is no Start date row', (
      tester,
    ) async {
      await openSheet(tester, event(rule: everyDay));
      expect(find.text('Start date'), findsNothing);
      expect(find.textContaining('until'), findsNothing);
    });

    testWidgets('Next occurrence lists the following days as a caption', (
      tester,
    ) async {
      await openSheet(tester, event(rule: everyDay, startDate: offset(-7)));
      expect(find.text('Next occurrence'), findsOneWidget);
      // Opened on today's occurrence, "next" is tomorrow — never the day the
      // Date row already names.
      expect(
        find.text(DateFormat.MMMEd('en').format(offset(1))),
        findsOneWidget,
      );
      expect(find.textContaining('then '), findsOneWidget);
      expect(find.byType(Chip), findsNothing);
    });

    testWidgets('an ended series reads No upcoming occurrences', (
      tester,
    ) async {
      await openSheet(
        tester,
        event(rule: everyDay, startDate: offset(-30), endDate: offset(-2)),
        day: offset(-3),
      );
      expect(find.text('No upcoming occurrences'), findsOneWidget);
      expect(find.textContaining('then '), findsNothing);
    });
  });

  group('OCCURRENCES', () {
    testWidgets('the presence chips write immediately and read the tap back', (
      tester,
    ) async {
      final writes = <(DateTime, bool)>[];
      await openSheet(
        tester,
        event(rule: everyDay, startDate: offset(-14), tracksPresence: true),
        onPresenceChanged: (day, missed) => writes.add((day, missed)),
      );
      expect(find.text('Presence'), findsOneWidget);
      expect(
        dataOf(
          tester,
          SemanticsIds.eventDetailPresent,
        ).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(find.textContaining('attended'), findsOneWidget);
      expect(find.textContaining('Streak'), findsOneWidget);
      final attendedBefore = tester
          .widget<Text>(find.textContaining('attended'))
          .data;

      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.eventDetailMissed),
      );
      await tester.pumpAndSettle();
      expect(writes, [(today, true)]);
      // The adherence line moves with the tap, before the write lands.
      expect(
        tester.widget<Text>(find.textContaining('attended')).data,
        isNot(attendedBefore),
      );
      expect(
        dataOf(
          tester,
          SemanticsIds.eventDetailMissed,
        ).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(
        dataOf(
          tester,
          SemanticsIds.eventDetailPresent,
        ).flagsCollection.isSelected,
        Tristate.isFalse,
      );
      expect(find.byType(EventDetailSheet), findsOneWidget);
    });

    testWidgets('without the presence callback there are no chips', (
      tester,
    ) async {
      await openSheet(tester, event(rule: everyDay, tracksPresence: true));
      expect(find.text('Presence'), findsNothing);
      expect(find.byType(FormChip), findsNothing);
    });

    testWidgets('a tracked one-off shows the chips, no adherence and no Skip', (
      tester,
    ) async {
      // Decision B opens presence to a one-off; Skip this day stays a
      // recurring event's action, and a one-off's cancel needs its wiring.
      await openSheet(
        tester,
        event(tracksPresence: true),
        onPresenceChanged: (_, _) {},
      );
      expect(find.text('Presence'), findsOneWidget);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.eventDetailPresent),
        findsOneWidget,
      );
      expect(find.textContaining('attended'), findsNothing);
      expect(find.textContaining('Streak'), findsNothing);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.eventDetailSkip),
        findsNothing,
      );
    });

    testWidgets('an untracked one-off shows no chips, the callback wired', (
      tester,
    ) async {
      await openSheet(tester, event(), onPresenceChanged: (_, _) {});
      expect(find.text('Presence'), findsNothing);
      expect(find.byType(FormChip), findsNothing);
    });

    testWidgets('Skip this day pops skipOccurrence on a recurring event', (
      tester,
    ) async {
      final actions = await openSheet(tester, event(rule: everyDay));
      expect(find.text('OCCURRENCES'), findsOneWidget);
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.eventDetailSkip),
      );
      await tester.pumpAndSettle();
      expect(actions, [EventDetailAction.skipOccurrence]);
    });

    testWidgets('a day already skipped offers no Skip', (tester) async {
      EventSkips.updateCache(
        byEvent: {
          'e1': {today},
        },
      );
      await openSheet(tester, event(rule: everyDay, startDate: offset(-7)));
      expect(find.text('Skip this day'), findsNothing);
    });

    // Decision B of the analytics record (S1b): the kept chip says the
    // kind's verb, and a one-off is cancelled and restored in place.
    group('under the kind', () {
      setUp(() {
        CalendarCategories.updateCache(const [
          CalendarCategory(
            id: 'gym',
            name: 'Gym',
            colorValue: 0xFF43A047,
            iconKey: 'event',
            sortOrder: 0,
            isBuiltIn: false,
          ),
        ]);
      });

      tearDown(() {
        CategoryProfiles.resetCache();
        CalendarCategories.updateCache(const []);
      });

      void profile(CategoryKind kind, {String? markVerb}) =>
          CategoryProfiles.updateCache({
            'gym': CategoryProfile(
              id: 'p1',
              categoryId: 'gym',
              kind: kind,
              markVerb: markVerb,
            ),
          });

      String keptChip(WidgetTester tester) => tester
          .widget<FormChip>(
            find.ancestor(
              of: find.bySemanticsIdentifier(SemanticsIds.eventDetailPresent),
              matching: find.byType(FormChip),
            ),
          )
          .label;

      for (final (kind, word) in const [
        (CategoryKind.task, 'Done'),
        (CategoryKind.workout, 'Attended'),
        (CategoryKind.bill, 'Paid'),
      ]) {
        testWidgets('the kept chip reads $word under ${kind.name}', (
          tester,
        ) async {
          profile(kind);
          await openSheet(
            tester,
            event(rule: everyDay, tracksPresence: true),
            onPresenceChanged: (_, _) {},
          );
          expect(keptChip(tester), word);
          expect(dataOf(tester, SemanticsIds.eventDetailPresent).label, word);
          expect(find.text('Missed'), findsOneWidget);
        });
      }

      testWidgets('the owner\'s own verb is drawn as written', (tester) async {
        profile(CategoryKind.task, markVerb: 'Logged');
        await openSheet(
          tester,
          event(tracksPresence: true),
          onPresenceChanged: (_, _) {},
        );
        expect(keptChip(tester), 'Logged');
      });

      testWidgets('an unprofiled category still reads Present', (tester) async {
        await openSheet(
          tester,
          event(rule: everyDay, tracksPresence: true),
          onPresenceChanged: (_, _) {},
        );
        expect(keptChip(tester), 'Present');
      });

      testWidgets('the guide\'s unprofiled reader reads Present under a '
          'profiled category', (tester) async {
        profile(CategoryKind.task);
        await openSheet(
          tester,
          event(rule: everyDay, tracksPresence: true),
          onPresenceChanged: (_, _) {},
          profileOf: (_) => EffectiveProfile.unprofiled,
        );
        expect(keptChip(tester), 'Present');
      });

      testWidgets('a one-off is cancelled in place and restored', (
        tester,
      ) async {
        final writes = <(DateTime, bool)>[];
        final actions = await openSheet(
          tester,
          event(tracksPresence: true),
          onPresenceChanged: (_, _) {},
          onCancelChanged: (day, cancelled, {restore}) =>
              writes.add((day, cancelled)),
        );
        final presenceRow = tester.getRect(
          find.widgetWithText(FormChipRow, 'Presence'),
        );
        final cancel = find.bySemanticsIdentifier(
          SemanticsIds.eventDetailCancel,
        );
        expect(find.text('Cancel this event'), findsOneWidget);
        expect(find.text('Skip this day'), findsNothing);

        await tester.tap(cancel);
        await tester.pumpAndSettle();

        expect(writes, [(today, true)]);
        expect(actions, isEmpty, reason: 'the sheet stays open');
        expect(find.byType(EventDetailSheet), findsOneWidget);
        // The pair stays only as the invisible template sizing the row.
        expect(find.text('Presence').hitTestable(), findsNothing);
        expect(
          find.bySemanticsIdentifier(SemanticsIds.eventDetailPresent),
          findsNothing,
        );
        expect(cancel, findsNothing);
        expect(find.text('Event cancelled'), findsOneWidget);
        // The Cancelled row takes the presence row's slot and height.
        final cancelledRow = tester.getRect(
          find.widgetWithText(FormPickerRow, 'Cancelled'),
        );
        expect(cancelledRow.height, presenceRow.height);
        expect(cancelledRow.top, presenceRow.top);

        await tester.tap(
          find.bySemanticsIdentifier(SemanticsIds.eventDetailRestore),
        );
        await tester.pumpAndSettle();

        expect(writes, [(today, true), (today, false)]);
        expect(find.text('Cancelled'), findsNothing);
        expect(find.text('Presence'), findsOneWidget);
        expect(cancel, findsOneWidget);
        expect(find.text('Event cancelled'), findsNothing);
        expect(actions, isEmpty);
      });

      testWidgets('the cancel\'s Undo restores the one-off', (tester) async {
        final writes = <(DateTime, bool)>[];
        await openSheet(
          tester,
          event(),
          onCancelChanged: (day, cancelled, {restore}) =>
              writes.add((day, cancelled)),
        );
        await tester.tap(
          find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
        );
        await tester.pumpAndSettle();
        expect(find.text('Cancelled'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();

        expect(writes, [(today, true), (today, false)]);
        expect(find.text('Cancelled'), findsNothing);
        expect(find.text('Cancel this event'), findsOneWidget);
      });

      testWidgets('a sheet opened on a cancelled one-off shows it Cancelled', (
        tester,
      ) async {
        EventSkips.updateCache(
          byEvent: {
            'e1': {today},
          },
        );
        await openSheet(
          tester,
          event(tracksPresence: true),
          onPresenceChanged: (_, _) {},
          onCancelChanged: (_, _, {restore}) {},
        );
        expect(find.text('Cancelled'), findsOneWidget);
        expect(
          find.bySemanticsIdentifier(SemanticsIds.eventDetailRestore),
          findsOneWidget,
        );
        expect(find.text('Presence').hitTestable(), findsNothing);
      });

      testWidgets('a recurring event still skips its day and closes', (
        tester,
      ) async {
        final writes = <(DateTime, bool)>[];
        final actions = await openSheet(
          tester,
          event(rule: everyDay),
          onCancelChanged: (day, cancelled, {restore}) =>
              writes.add((day, cancelled)),
        );
        expect(
          find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
          findsNothing,
        );

        await tester.tap(
          find.bySemanticsIdentifier(SemanticsIds.eventDetailSkip),
        );
        await tester.pumpAndSettle();

        expect(actions, [EventDetailAction.skipOccurrence]);
        expect(writes, isEmpty);
      });

      group('a restore gives the mark back', () {
        final restores = <(bool, PresenceStatus?)>[];
        tearDown(() {
          EventPresence.resetCache();
          restores.clear();
        });

        // Assumed absent, so a day whose mark the cancel cleared reads
        // missed unless the restore writes the mark back.
        final doneOneOff = event(
          tracksPresence: true,
        ).copyWith(assumeAbsent: true);

        /// The cancel's side of `EventSkipService.markSkipped`: the day's
        /// mark leaves the facade.
        void onCancel(DateTime day, bool cancelled, {PresenceStatus? restore}) {
          restores.add((cancelled, restore));
          if (cancelled) EventPresence.updateCache(byEvent: const {});
        }

        bool keptSelected(WidgetTester tester) => tester
            .widget<FormChip>(
              find.ancestor(
                of: find.bySemanticsIdentifier(SemanticsIds.eventDetailPresent),
                matching: find.byType(FormChip),
              ),
            )
            .selected;

        testWidgets('a Done one-off cancelled and restored is Done again', (
          tester,
        ) async {
          profile(CategoryKind.task);
          EventPresence.updateCache(
            byEvent: {
              'e1': {today: PresenceStatus.present},
            },
          );
          await openSheet(
            tester,
            doneOneOff,
            onPresenceChanged: (_, _) {},
            onCancelChanged: onCancel,
          );
          expect(keptSelected(tester), isTrue);

          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.eventDetailRestore),
          );
          await tester.pumpAndSettle();

          expect(restores, [(true, null), (false, PresenceStatus.present)]);
          expect(keptSelected(tester), isTrue, reason: 'not missed');
        });

        testWidgets('a mark set in the sheet is the one handed back', (
          tester,
        ) async {
          await openSheet(
            tester,
            doneOneOff,
            onPresenceChanged: (_, _) {},
            onCancelChanged: onCancel,
          );
          expect(keptSelected(tester), isFalse);
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.eventDetailPresent),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Undo'));
          await tester.pumpAndSettle();

          expect(restores.last, (false, PresenceStatus.present));
          expect(keptSelected(tester), isTrue);
        });

        testWidgets('the Undo after the sheet closed hands the mark back', (
          tester,
        ) async {
          EventPresence.updateCache(
            byEvent: {
              'e1': {today: PresenceStatus.present},
            },
          );
          await openSheet(
            tester,
            doneOneOff,
            onPresenceChanged: (_, _) {},
            onCancelChanged: onCancel,
          );
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.eventDetailClose),
          );
          await tester.pumpAndSettle();
          expect(find.byType(EventDetailSheet), findsNothing);

          await tester.tap(find.text('Undo'));
          await tester.pumpAndSettle();

          expect(restores, [(true, null), (false, PresenceStatus.present)]);
        });

        testWidgets('an unmarked one-off restores unmarked', (tester) async {
          await openSheet(
            tester,
            doneOneOff,
            onPresenceChanged: (_, _) {},
            onCancelChanged: onCancel,
          );
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.bySemanticsIdentifier(SemanticsIds.eventDetailRestore),
          );
          await tester.pumpAndSettle();

          expect(restores, [(true, null), (false, null)]);
          // The event's own answer again: assumed absent.
          expect(keptSelected(tester), isFalse);
        });
      });

      // The cancel keeps the sheet's geometry: one row for one row, so the
      // rows below and the content-tall sheet's top never move.
      for (final scale in const [1.0, 2.0]) {
        for (final tracked in const [false, true]) {
          testWidgets('cancelling a${tracked ? ' tracked' : 'n untracked'} '
              'one-off moves nothing at $scale', (tester) async {
            EventAlerts.updateCache(
              byEvent: {
                'e1': const [
                  EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring),
                ],
              },
            );
            await openSheet(
              tester,
              event(
                tracksPresence: tracked,
                time: const EventTime(startMinute: 450),
              ),
              textScale: scale,
              onPresenceChanged: tracked ? (_, _) {} : null,
              onCancelChanged: (_, _, {restore}) {},
            );
            final alerts = find.text('ALERTS');
            final top = tester.getRect(alerts).top;
            final cancelRect = tester.getRect(
              find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
            );

            await tester.tap(
              find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(tester.getRect(alerts).top, top);
            final restore = find.bySemanticsIdentifier(
              SemanticsIds.eventDetailRestore,
            );
            // Restore stands where Cancel stood, at its height.
            expect(tester.getRect(restore), cancelRect);
            if (scale == 1.0) {
              expect(tester.getRect(restore).height, FormMetrics.rowMinHeight);
            }
            expect(
              find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
              findsNothing,
            );
            expect(find.text('Cancelled'), findsOneWidget);
          });
        }
      }

      testWidgets('an untracked one-off\'s Restore carries the Cancelled '
          'word and is one 48 dp target', (tester) async {
        await openSheet(tester, event(), onCancelChanged: (_, _, {restore}) {});
        await tester.tap(
          find.bySemanticsIdentifier(SemanticsIds.eventDetailCancel),
        );
        await tester.pumpAndSettle();

        final restore = find.bySemanticsIdentifier(
          SemanticsIds.eventDetailRestore,
        );
        expect(tester.getRect(restore).height, FormMetrics.rowMinHeight);
        expect(
          find.descendant(of: restore, matching: find.text('Cancelled')),
          findsOneWidget,
        );
        final data = dataOf(tester, SemanticsIds.eventDetailRestore);
        expect(data.label, contains('Restore'));
        expect(data.hasAction(SemanticsAction.tap), isTrue);
      });
    });
  });

  group('ALERTS', () {
    testWidgets('one row per alert, its kind as the value, tapping opens the '
        'editor', (tester) async {
      EventAlerts.updateCache(
        byEvent: {
          'e1': const [
            EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring),
            EventAlert(
              id: 'a2',
              eventId: 'e1',
              mode: AlertMode.notify,
              offsetMinutes: 30,
            ),
          ],
        },
      );
      final actions = await openSheet(
        tester,
        event(time: const EventTime(startMinute: 450)),
      );
      expect(find.text('ALERTS'), findsOneWidget);
      expect(find.text('At start'), findsOneWidget);
      expect(find.text('Alarm'), findsOneWidget);
      expect(find.text('30 min before'), findsOneWidget);
      expect(find.text('Reminder'), findsOneWidget);
      expect(find.text('Remove after it rings'), findsNothing);

      await tester.tap(find.text('At start'));
      await tester.pumpAndSettle();
      expect(actions, [EventDetailAction.edit]);
    });

    // The Mac holds no registration of an alert it lists: its next instant is
    // the plan's there, the one the phone rings at.
    testWidgets('a device that cannot ring still says when an alert is '
        'next', (tester) async {
      final subject = event(
        startDate: offset(1),
        time: const EventTime(startMinute: 450),
      );
      late AppDatabase db;
      await tester.runAsync(() async {
        db = await openTestDatabase();
        SettingsService.forTesting(db);
        await CategoryService.forTesting(db);
        await EventSkipService.forTesting(db);
        await PublicHolidayService.forTesting(db);
        await (await CalendarEventService.forTesting(db)).upsert(subject);
        await (await EventAlertService.forTesting(db)).replaceForEvent('e1', [
          const EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring),
        ]);
      });
      bindAlertDelivery(canDeliver: false);
      AlertScheduler.forTesting(
        db: db,
        gateway: GetIt.I<AlertGateway>(),
        databaseName: 'gym_notes',
      );
      addTearDown(() async {
        CalendarEventService.reset();
        CategoryService.reset();
        EventAlertService.reset();
        EventSkipService.reset();
        PublicHolidayService.reset();
        SettingsService.reset();
        await db.close();
      });

      await openSheet(tester, subject, day: offset(1));
      final next =
          'Alarm · Next ${DateFormat.MMMEd('en').format(offset(1))} 07:30';
      for (var i = 0; i < 100 && find.text(next).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }

      expect(find.text(next), findsOneWidget);
    });

    testWidgets('Remove after it rings is a fact row under the alerts', (
      tester,
    ) async {
      EventAlerts.updateCache(
        byEvent: {
          'e1': const [
            EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring),
          ],
        },
      );
      await openSheet(
        tester,
        event(time: const EventTime(startMinute: 450), removeAfterAlert: true),
      );
      expect(find.text('Remove after it rings'), findsOneWidget);
    });

    testWidgets("an all-day alert's time follows the phone's clock", (
      tester,
    ) async {
      EventAlerts.updateCache(
        byEvent: {
          'e1': const [
            EventAlert(
              id: 'a1',
              eventId: 'e1',
              daysBefore: 1,
              dayMinute: 20 * 60,
            ),
          ],
        },
      );
      await openSheet(tester, event());
      expect(find.text('The day before, 20:00'), findsOneWidget);

      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.eventDetailClose),
      );
      await tester.pumpAndSettle();
      await openSheet(tester, event(), use24HourFormat: false);
      expect(find.text('The day before, 8:00 PM'), findsOneWidget);
      expect(find.text('The day before, 20:00'), findsNothing);
    });

    testWidgets('a switched-off own alert is not listed, and the group goes '
        'with the last of them', (tester) async {
      EventAlerts.updateCache(
        byEvent: {
          'e1': const [
            EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring),
            EventAlert(
              id: 'a2',
              eventId: 'e1',
              mode: AlertMode.notify,
              offsetMinutes: 30,
              enabled: false,
            ),
          ],
        },
      );
      await openSheet(tester, event(time: const EventTime(startMinute: 450)));

      expect(find.text('At start'), findsOneWidget);
      // The hub dims this one and shows its switch off; the sheet must not
      // draw it like an armed alert whose registry read is still in flight.
      expect(find.text('30 min before'), findsNothing);

      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.eventDetailClose),
      );
      await tester.pumpAndSettle();
      EventAlerts.updateCache(
        byEvent: {
          'e1': const [
            EventAlert(
              id: 'a1',
              eventId: 'e1',
              mode: AlertMode.ring,
              enabled: false,
            ),
          ],
        },
      );
      await openSheet(tester, event(time: const EventTime(startMinute: 450)));

      expect(find.text('At start'), findsNothing);
      expect(find.text('ALERTS'), findsNothing);
    });

    group('inherited from the category', () {
      setUp(() {
        CalendarCategories.updateCache(const [
          CalendarCategory(
            id: 'gym',
            name: 'Gym',
            colorValue: 0xFF43A047,
            iconKey: 'event',
            sortOrder: 0,
            isBuiltIn: false,
          ),
        ]);
        EventAlerts.updateCategoryCache(
          byCategory: {
            'gym': const [
              CategoryAlert(
                id: 'c1',
                categoryId: 'gym',
                offsetMinutes: 15,
                daysBefore: 1,
              ),
            ],
          },
        );
      });

      tearDown(() => CalendarCategories.updateCache(const []));

      testWidgets('an inherited alert follows the own ones, captioned with '
          'its category, and still opens the editor', (tester) async {
        EventAlerts.updateCache(
          byEvent: {
            'e1': const [
              EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring),
            ],
          },
        );
        final actions = await openSheet(
          tester,
          event(time: const EventTime(startMinute: 450)),
        );

        expect(find.text('At start'), findsOneWidget);
        expect(find.text('15 min before'), findsOneWidget);
        expect(find.text('From Gym'), findsOneWidget);
        FormPickerRow rowReading(String label) => tester.widget(
          find.byWidgetPredicate((w) => w is FormPickerRow && w.label == label),
        );
        expect(rowReading('At start').caption, isNull);
        expect(rowReading('15 min before').caption, 'From Gym');
        expect(
          tester.getTopLeft(find.text('15 min before')).dy,
          greaterThan(tester.getTopLeft(find.text('At start')).dy),
        );

        await tester.tap(find.text('15 min before'));
        await tester.pumpAndSettle();
        expect(actions, [EventDetailAction.edit]);
      });

      testWidgets('an alert the category paused is not listed', (tester) async {
        EventAlerts.updateCategoryCache(
          byCategory: {
            'gym': const [
              CategoryAlert(
                id: 'c1',
                categoryId: 'gym',
                offsetMinutes: 15,
                enabled: false,
              ),
            ],
          },
        );
        await openSheet(tester, event(time: const EventTime(startMinute: 450)));

        expect(find.text('15 min before'), findsNothing);
        expect(find.text('From Gym'), findsNothing);
      });

      testWidgets('an opted-out event lists none of them', (tester) async {
        await openSheet(
          tester,
          event(
            time: const EventTime(startMinute: 450),
          ).copyWith(categoryAlerts: false),
        );

        expect(find.text('From Gym'), findsNothing);
        expect(find.text('ALERTS'), findsNothing);
      });
    });
  });

  group('the linked note', () {
    testWidgets('shows its title once resolved and opens on tap', (
      tester,
    ) async {
      final actions = await openSheet(
        tester,
        event(noteId: 'n1'),
        resolveNoteTitle: (_) async => 'Leg day log',
      );
      expect(find.text('DETAILS'), findsOneWidget);
      expect(find.text('Linked note'), findsOneWidget);
      expect(find.text('Leg day log'), findsOneWidget);
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.eventDetailNote),
      );
      await tester.pumpAndSettle();
      expect(actions, [EventDetailAction.openNote]);
    });

    testWidgets('an empty title reads Untitled Note', (tester) async {
      await openSheet(
        tester,
        event(noteId: 'n1'),
        resolveNoteTitle: (_) async => '',
      );
      expect(find.text('Untitled Note'), findsOneWidget);
    });

    testWidgets('a missing note reads Not found with the full sentence as '
        'its semantics', (tester) async {
      await openSheet(
        tester,
        event(noteId: 'n1'),
        resolveNoteTitle: (_) async => null,
      );
      expect(find.text('Not found'), findsOneWidget);
      expect(
        dataOf(tester, SemanticsIds.eventDetailNote).label,
        'Linked note no longer exists',
      );
    });

    testWidgets('without a resolver the row still stands, with no title', (
      tester,
    ) async {
      await openSheet(tester, event(noteId: 'n1'));
      expect(find.text('Linked note'), findsOneWidget);
      expect(find.text('Untitled Note'), findsNothing);
      expect(find.text('Not found'), findsNothing);
    });
  });

  group('layout stress', () {
    testWidgets('German at text scale 2.0 on a 360 × 780 phone lays out '
        'without overflow', (tester) async {
      EventAlerts.updateCache(
        byEvent: {
          'e1': const [
            EventAlert(
              id: 'a1',
              eventId: 'e1',
              mode: AlertMode.notify,
              offsetMinutes: 30,
            ),
          ],
        },
      );
      await openSheet(
        tester,
        event(
          title: 'Schwere Woche mit Kniebeugen und Kreuzheben',
          rule: everyDay,
          startDate: offset(-7),
          endDate: offset(60),
          time: const EventTime(startMinute: 18 * 60, durationMinutes: 75),
          description: '- [ ] Aufwärmen 10 Min.\n- [ ] Kniebeuge 5×5',
          noteId: 'n1',
          priority: 2,
          tracksPresence: true,
        ),
        locale: const Locale('de'),
        size: const Size(360, 780),
        textScale: 2.0,
        onPresenceChanged: (_, _) {},
        resolveNoteTitle: (_) async => 'Beintag-Log',
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Uhrzeit'), findsOneWidget);
      expect(find.text('Anwesenheit'), findsOneWidget);
      expect(find.text('Diesen Tag auslassen'), findsOneWidget);
      expect(find.text('Bearbeiten'), findsOneWidget);
      final sheet = tester.getRect(find.byType(EventDetailSheet));
      expect(sheet.height, lessThanOrEqualTo(780 * 0.92 + 1));
    });

    testWidgets('a cancelled one-off in German at text scale 2.0 keeps the '
        'presence row\'s height', (tester) async {
      Future<void> open() => openSheet(
        tester,
        event(title: 'Zahnarzt', tracksPresence: true),
        locale: const Locale('de'),
        size: const Size(360, 780),
        textScale: 2.0,
        onPresenceChanged: (_, _) {},
        onCancelChanged: (_, _, {restore}) {},
      );
      await open();
      expect(tester.takeException(), isNull);
      final before = tester
          .getSize(find.widgetWithText(FormChipRow, 'Anwesenheit'))
          .height;
      await tester.pumpWidget(const SizedBox.shrink());

      // Opened cancelled, so no confirmation is up over the sheet.
      EventSkips.updateCache(
        byEvent: {
          'e1': {today},
        },
      );
      await open();

      expect(tester.takeException(), isNull);
      expect(find.text('Abgesagt'), findsOneWidget);
      expect(find.text('Wiederherstellen'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(FormPickerRow, 'Abgesagt')).height,
        before,
      );
    });

    testWidgets('every driver id is on the sheet', (tester) async {
      await openSheet(
        tester,
        event(
          rule: everyDay,
          startDate: offset(-7),
          description: 'Squats',
          noteId: 'n1',
          tracksPresence: true,
        ),
        onPresenceChanged: (_, _) {},
      );
      for (final id in [
        SemanticsIds.eventDetailEdit,
        SemanticsIds.eventDetailClose,
        SemanticsIds.eventDetailDescription,
        SemanticsIds.eventDetailPresent,
        SemanticsIds.eventDetailMissed,
        SemanticsIds.eventDetailSkip,
        SemanticsIds.eventDetailNote,
      ]) {
        expect(find.bySemanticsIdentifier(id), findsOneWidget, reason: id);
      }
    });
  });
}
