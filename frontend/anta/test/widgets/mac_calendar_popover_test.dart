import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart' show CalendarFormat;

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_spacing.dart';
import 'package:anta/constants/calendar_cell_metrics.dart';
import 'package:anta/constants/calendar_colors.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart' show AppDatabase;
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_panel_mode.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/share_overview.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/sidebar_hidden.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/day_timeline_view.dart';
import 'package:anta/widgets/event_anchor.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/form_sheet_presenter.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/shared_event_sheet.dart';

import '../support/fake_share_service.dart';
import 'support/seated_calendar_harness.dart';

/// The small window an event's details stand in beside its title or its card
/// (`docs/macos-calendar-spec.md` §8).
void main() {
  final calendar = SeatedCalendar.register();

  const wide = SeatedCalendar.wide;
  const small = SeatedCalendar.small;
  final june = SeatedCalendar.june;

  final editor = find.byType(EventEditorSheet);

  Finder title(String id, DateTime day) =>
      calendar.byId(SemanticsIds.calendarTitle(id, day));

  Finder card(String id) => calendar.byId(SemanticsIds.eventRow(id));

  /// The card, block or chip of the day column that [part] is in.
  Finder anchorOf(Finder part) =>
      find.ancestor(of: part, matching: find.byType(EventAnchor));

  Rect popover(WidgetTester tester) => tester.getRect(calendar.popover);

  Future<void> escape(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await calendar.settle(tester);
  }

  /// Makes an event of [id] on [day], and shows June again, which each write
  /// takes the grid away from.
  Future<CalendarEvent> add(
    WidgetTester tester,
    String id,
    DateTime day, {
    RecurrenceRule rule = const OneTimeRecurrence(),
  }) async {
    final event = SeatedCalendar.checkup.copyWith(
      id: id,
      title: id,
      startDate: day,
      rule: rule,
    );
    await calendar.dispatch(tester, CreateCalendarEvent(event: event));
    await calendar.dispatch(tester, SeatedCalendar.select(june));
    return event;
  }

  /// The spec's §8 against the clicked [anchor], in a window of [size].
  void expectBeside(WidgetTester tester, Finder anchor, Size size) {
    final place = popover(tester);
    final clicked = tester.getRect(anchor);
    const gap = ShellMetrics.popoverGap;
    const margin = ShellMetrics.popoverWindowMargin;
    const needed = ShellMetrics.popoverWidth + gap + margin;
    // It stands on whole pixels, which a cell does not.
    Matcher near(double value) => moreOrLessEquals(value, epsilon: 0.51);
    expect(place.topLeft, place.topLeft.round());
    expect(place.width, near(ShellMetrics.popoverWidth));
    if (size.width - clicked.right >= needed) {
      expect(place.left, near(clicked.right + gap));
    } else if (clicked.left >= needed) {
      expect(place.right, near(clicked.left - gap));
    } else if (size.width - clicked.right > clicked.left) {
      expect(place.right, near(size.width - margin));
    } else {
      expect(place.left, near(margin));
    }
    final top = clicked.top - ShellMetrics.popoverAnchorLift;
    expect(place.top, greaterThanOrEqualTo(margin));
    expect(place.bottom, lessThanOrEqualTo(size.height - margin + 0.51));
    if (top + place.height <= size.height - margin) {
      expect(place.top, near(top < margin ? margin : top));
    } else {
      expect(place.bottom, near(size.height - margin));
    }
  }

  for (final size in [wide, small]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      for (final zoom in const [1.0, 2.0]) {
        testWidgets('at ${size.width.toInt()} x ${size.height.toInt()} in '
            '${locale.languageCode} at $zoom it stands beside the first and '
            'the last title of the grid, and beside a card', (tester) async {
          final isWide = size == wide;
          // Both edges of the grid, on its first page row and on its last.
          final days = isWide
              ? [
                  DateTime.utc(2025, 5, 26),
                  DateTime.utc(2025, 6),
                  DateTime.utc(2025, 6, 30),
                  DateTime.utc(2025, 7, 6),
                ]
              : [DateTime.utc(2025, 6, 16), DateTime.utc(2025, 6, 22)];
          await calendar.real(tester, () async {
            for (final (i, day) in days.indexed) {
              calendar.bloc.add(
                CreateCalendarEvent(
                  event: SeatedCalendar.checkup.copyWith(
                    id: 'edge$i',
                    title: 'Edge $i',
                    startDate: day,
                  ),
                ),
              );
              await calendar.bloc.stream.first;
            }
          });
          // There the grid has titles while it has the window to itself.
          DayColumnHidden.instance.value = !isWide;
          await calendar.real(tester, () async {
            calendar.bloc.add(SeatedCalendar.select(june));
            await calendar.bloc.stream.first;
          });
          await calendar.pump(
            tester,
            surface: size,
            locale: locale,
            zoom: zoom,
            format: isWide ? CalendarFormat.month : CalendarFormat.week,
          );
          var opened = 0;
          for (final (i, day) in days.indexed) {
            final name = title('edge$i', day);
            if (name.evaluate().isEmpty) continue;
            await calendar.click(tester, name);
            expect(calendar.details, findsOneWidget, reason: '$day');
            expectBeside(tester, name, size);
            await escape(tester);
            expect(calendar.popover, findsNothing);
            opened++;
          }
          expect(opened, days.length);

          await calendar.dispatch(tester, SeatedCalendar.select(june));
          DayColumnHidden.instance.value = false;
          await calendar.settle(tester);
          await tester.ensureVisible(card('leg'));
          await calendar.settle(tester);
          await calendar.click(tester, card('leg'));
          expectBeside(tester, card('leg'), size);
          await escape(tester);
        });
      }
    }
  }

  testWidgets('beside a block of the timeline and an all-day chip over it', (
    tester,
  ) async {
    await calendar.real(
      tester,
      () => calendar.settings.setCalendarPanelMode(CalendarPanelMode.timeline),
    );
    await calendar.pump(tester);
    for (final name in ['Leg day', 'Checkup']) {
      final text = find.descendant(
        of: find.byType(DayTimelineView),
        matching: find.text(name),
      );
      await calendar.click(tester, text);
      expectBeside(tester, anchorOf(text), wide);
      await escape(tester);
    }
  });

  testWidgets('a smaller and a larger window take it along with its title', (
    tester,
  ) async {
    await calendar.pump(tester);
    final name = title('dentist', SeatedCalendar.one);
    await calendar.click(tester, name);
    for (final size in const [Size(1100, 700), Size(1500, 900)]) {
      tester.view.physicalSize = size;
      await calendar.settle(tester);
      expect(name, findsOneWidget);
      expectBeside(tester, name, size);
    }
    // There the days have bars, and the title is gone.
    final last = popover(tester);
    tester.view.physicalSize = small;
    await calendar.settle(tester);
    expect(name, findsNothing);
    expect(popover(tester).left, lessThanOrEqualTo(last.left));
    expect(Offset.zero & small, _holds(popover(tester)));
    await escape(tester);
    expect(calendar.popover, findsNothing);
  });

  testWidgets('what moves on the page beneath leaves it where it is', (
    tester,
  ) async {
    await calendar.pump(tester);
    await calendar.click(tester, card('leg'));
    final place = popover(tester);
    final before = tester.getRect(card('leg'));
    await calendar.dispatch(
      tester,
      CreateCalendarEvent(
        event: SeatedCalendar.legDay.copyWith(
          id: 'early',
          title: 'Early',
          time: const EventTime(startMinute: 300),
        ),
      ),
    );
    await calendar.dispatch(tester, SeatedCalendar.select(SeatedCalendar.two));
    expect(tester.getRect(card('leg')).top, greaterThan(before.top));
    expect(popover(tester), place);
  });

  group('a click outside it closes it and does nothing else:', () {
    for (final (name, target) in <(String, Offset Function(WidgetTester))>[
      ('on another title', (t) => t.getCenter(title('leg', june))),
      ('on a day', (t) => calendar.beside(t, DateTime.utc(2025, 6, 23))),
      (
        'on a button of the toolbar',
        (t) => t.getCenter(calendar.byId(SemanticsIds.calendarFilterOpen)),
      ),
      (
        'on the sidebar',
        (t) => t.getCenter(calendar.byId(SemanticsIds.sidebarAlerts)),
      ),
    ]) {
      for (final buttons in [kPrimaryButton, kSecondaryButton]) {
        final which = buttons == kPrimaryButton ? '' : ', the right button';
        testWidgets('$name$which', (tester) async {
          await calendar.pump(tester);
          await calendar.click(tester, title('dentist', SeatedCalendar.one));
          final at = target(tester);
          expect(popover(tester).contains(at), isFalse);
          final before = calendar.state;
          final section = calendar.shell.controller.section;
          await calendar.clickAt(tester, at, buttons: buttons);
          expect(calendar.popover, findsNothing);
          expect(calendar.panel, findsNothing);
          expect(calendar.details, findsNothing);
          expect(
            find.byWidgetPredicate((widget) => widget is PopupMenuItem),
            findsNothing,
          );
          expect(calendar.state, before);
          expect(calendar.selected, SeatedCalendar.one);
          expect(calendar.shell.controller.section, section);
        });
      }
    }
  });

  testWidgets('the second click of the pair that closes it does not reach the '
      'day under it', (tester) async {
    await calendar.pump(tester);
    await calendar.click(tester, title('dentist', SeatedCalendar.one));
    await calendar.pairAt(
      tester,
      calendar.beside(tester, DateTime.utc(2025, 6, 23)),
    );
    expect(calendar.popover, findsNothing);
    expect(calendar.selected, SeatedCalendar.one);
    expect(editor, findsNothing);
  });

  testWidgets('its title alone wears a line in its colour while it is open', (
    tester,
  ) async {
    await calendar.pump(tester);
    final name = title('dentist', SeatedCalendar.one);
    BoxDecoration chip(Finder name) => tester
        .widgetList<DecoratedBox>(
          find.descendant(of: name, matching: find.byType(DecoratedBox)),
        )
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .firstWhere(
          (box) =>
              box.borderRadius ==
              BorderRadius.circular(CalendarCellMetrics.chipRadius),
        );
    expect(chip(name).border, isNull);
    await calendar.click(tester, name);
    final line = (chip(name).border! as Border).top;
    expect(line.width, 1.5);
    expect(chip(title('leg', june)).border, isNull);

    await escape(tester);
    expect(chip(name).border, isNull);
  });

  group('in the day column', () {
    /// The box that [part]'s event draws the line round itself in, if there is
    /// one now.
    Finder boxOf(Finder part) => find
        .descendant(of: anchorOf(part), matching: find.byType(DecoratedBox))
        .first;

    BoxDecoration line(WidgetTester tester, Finder part) =>
        tester.widget<DecoratedBox>(boxOf(part)).decoration as BoxDecoration;

    /// What [part]'s event draws itself.
    Finder drawnOf(Finder part) => find
        .descendant(of: anchorOf(part), matching: find.byType(Material))
        .first;

    BorderRadiusGeometry? cornersOf(Material drawn) => switch (drawn.shape) {
      RoundedRectangleBorder(:final borderRadius) => borderRadius,
      _ => drawn.borderRadius,
    };

    final faded = find.byWidgetPredicate(
      (widget) =>
          widget is Opacity &&
          widget.opacity == CalendarColors.missedEventAlpha,
    );

    for (final (name, mode, title) in const [
      ('a card', CalendarPanelMode.day, 'Leg day'),
      ('a block', CalendarPanelMode.timeline, 'Leg day'),
      ('an all-day chip', CalendarPanelMode.timeline, 'Checkup'),
    ]) {
      final part = find.text(title);

      Future<void> open(WidgetTester tester, {bool isDark = false}) async {
        await calendar.real(
          tester,
          () => calendar.settings.setCalendarPanelMode(mode),
        );
        await calendar.pump(tester, day: june, isDark: isDark);
      }

      for (final isDark in [false, true]) {
        testWidgets('$name wears a line that shows on both sides of it while '
            'they are open, a missed one whole${isDark ? ', in dark' : ''}', (
          tester,
        ) async {
          await open(tester, isDark: isDark);
          for (final event in [SeatedCalendar.legDay, SeatedCalendar.checkup]) {
            await calendar.dispatch(
              tester,
              UpdateCalendarEvent(
                event: event.copyWith(
                  // The hardest on its ground.
                  colorValue: isDark ? 0xFF1A237E : 0xFFFFEB3B,
                  tracksPresence: true,
                  assumeAbsent: true,
                ),
              ),
            );
          }
          expect(line(tester, part).border, isNull);

          await calendar.click(tester, anchorOf(part));
          expect(calendar.popover, findsOneWidget);
          final side = (line(tester, part).border! as Border).top;
          expect(side.width, CalendarCellMetrics.openStroke);
          final drawn = tester.widget<Material>(drawnOf(part));
          expect(line(tester, part).borderRadius, cornersOf(drawn));
          expect(tester.getRect(boxOf(part)), tester.getRect(drawnOf(part)));
          final page = Theme.of(
            tester.element(part.last),
          ).colorScheme.pageGround;
          // A chip paints its ground on its Material, not with it.
          final own =
              drawn.color ??
              tester
                  .widget<ActionChip>(
                    find.ancestor(of: part, matching: find.byType(ActionChip)),
                  )
                  .backgroundColor!;
          for (final ground in [page, Color.alphaBlend(own, page)]) {
            expect(
              MarkerContrast.contrastRatio(
                side.color.computeLuminance(),
                ground.computeLuminance(),
              ),
              greaterThanOrEqualTo(MarkerContrast.hollowMinContrastRatio),
              reason: '${side.color} on $ground',
            );
          }
          expect(
            find.descendant(of: anchorOf(part), matching: faded),
            findsOneWidget,
          );
          expect(find.ancestor(of: boxOf(part), matching: faded), findsNothing);

          await escape(tester);
          expect(line(tester, part).border, isNull);
        });
      }

      testWidgets('$name has the line of the keys at its own corners', (
        tester,
      ) async {
        await open(tester);
        Focus.of(tester.element(part.last)).requestFocus();
        await calendar.frame(tester);
        final keys =
            tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: find.descendant(
                              of: anchorOf(part),
                              matching: find.byType(FocusRing),
                            ),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration;
        expect((keys.border! as Border).top.width, ShellMetrics.focusRingWidth);
        expect(
          keys.borderRadius,
          cornersOf(tester.widget<Material>(drawnOf(part))),
        );
      });
    }

    for (final event in [SeatedCalendar.legDay, SeatedCalendar.checkup]) {
      testWidgets("a partner's in the Outlined look, "
          '${event.time == null ? 'a chip' : 'a block'}, has a wider one than '
          'its own outline', (tester) async {
        await calendar.real(
          tester,
          () => calendar.settings.setCalendarPanelMode(
            CalendarPanelMode.timeline,
          ),
        );
        await calendar.makePartners(tester, event.id);
        await calendar.pump(tester, day: june);
        final part = find.text(event.title);
        final shape = tester.widget<Material>(drawnOf(part)).shape!;
        final own = (shape as OutlinedBorder).side;
        expect(own.width, isPositive);
        await calendar.click(tester, anchorOf(part));
        expect(calendar.popover, findsOneWidget);
        expect(
          (line(tester, part).border! as Border).top.width,
          own.width + CalendarCellMetrics.openStroke,
        );
      });
    }
  });

  group('the trip', () {
    for (final (name, target) in [
      ('a title', () => title('dentist', SeatedCalendar.one)),
      ('a card', () => card('dentist')),
    ]) {
      testWidgets('from $name through Edit and back comes back to its place, '
          'with what was saved', (tester) async {
        await calendar.pump(tester, day: SeatedCalendar.one);
        await calendar.click(tester, target());
        final place = popover(tester);
        await calendar.click(
          tester,
          calendar.byId(SemanticsIds.eventDetailEdit),
        );
        expect(calendar.popover, findsNothing);
        expect(
          find.descendant(of: calendar.panel, matching: editor),
          findsOneWidget,
        );
        await escape(tester);
        expect(popover(tester), place);

        await calendar.click(
          tester,
          calendar.byId(SemanticsIds.eventDetailEdit),
        );
        Navigator.of(tester.element(editor)).pop(
          EventEditorSaved(
            SeatedCalendar.dentist.copyWith(
              title: 'Dentist, the one behind the station, with the X-rays',
            ),
          ),
        );
        await calendar.settle(tester);
        expect(
          find.descendant(
            of: calendar.popover,
            matching: find.textContaining('X-rays'),
          ),
          findsOneWidget,
        );
        expect(popover(tester).left, place.left);
        expect(popover(tester).height, greaterThan(place.height));
        expectBeside(tester, target(), wide);
      });
    }

    testWidgets('of an event that a filter now hides comes back to its last '
        'place', (tester) async {
      await calendar.pump(tester, day: SeatedCalendar.one);
      await calendar.dispatch(
        tester,
        const ChangeCalendarFilters(
          filters: CalendarGridFilters(hiddenCategoryIds: {'other'}),
        ),
      );
      final name = title('dentist', SeatedCalendar.one);
      await calendar.click(tester, name);
      final place = popover(tester);
      await calendar.click(tester, calendar.byId(SemanticsIds.eventDetailEdit));
      Navigator.of(tester.element(editor)).pop(
        EventEditorSaved(SeatedCalendar.dentist.copyWith(categoryId: 'other')),
      );
      await calendar.settle(tester);
      expect(name, findsNothing);
      expect(calendar.details, findsOneWidget);
      expect(popover(tester).topLeft, place.topLeft);
    });

    testWidgets('of an event moved to another day, or deleted, is over', (
      tester,
    ) async {
      await calendar.pump(tester, day: SeatedCalendar.one);
      for (final result in [
        EventEditorSaved(
          SeatedCalendar.dentist.copyWith(startDate: SeatedCalendar.two),
        ),
        const EventEditorDeleted('dentist'),
      ]) {
        final day = result is EventEditorDeleted
            ? SeatedCalendar.two
            : SeatedCalendar.one;
        await calendar.click(tester, title('dentist', day));
        await calendar.click(
          tester,
          calendar.byId(SemanticsIds.eventDetailEdit),
        );
        Navigator.of(tester.element(editor)).pop(result);
        await calendar.settle(tester);
        expect(calendar.popover, findsNothing);
        expect(calendar.panel, findsNothing);
      }
      expect(title('dentist', SeatedCalendar.two), findsNothing);
    });
  });

  testWidgets('a repeating event opens on the day that was clicked', (
    tester,
  ) async {
    await calendar.pump(tester);
    await add(
      tester,
      'daily',
      SeatedCalendar.one,
      rule: const DailyRecurrence(),
    );
    final day = SeatedCalendar.one.add(const Duration(days: 1));
    await calendar.click(tester, title('daily', day));
    expectBeside(tester, title('daily', day), wide);
    expect(calendar.selected, day);
    await calendar.click(tester, calendar.byId(SemanticsIds.eventDetailSkip));
    expect(calendar.popover, findsNothing);
    expect(title('daily', day), findsNothing);
  });

  testWidgets("a partner's event has its read sheet there, by its name", (
    tester,
  ) async {
    await calendar.makePartners(tester, 'leg');
    await calendar.pump(tester, day: june);
    for (final target in [title('leg', june), card('leg')]) {
      await calendar.click(tester, target);
      expect(
        find.descendant(
          of: calendar.popover,
          matching: find.byType(SharedEventSheet),
        ),
        findsOneWidget,
      );
      expectBeside(tester, target, wide);
      final name = tester.getSemantics(find.byType(FormPopoverName));
      expect(name.label, startsWith('From '));
      expect(name.flagsCollection.namesRoute, isTrue);
      await escape(tester);
    }
  });

  testWidgets('an event that is deleted under it leaves it where it is', (
    tester,
  ) async {
    await calendar.pump(tester);
    await calendar.click(tester, title('dentist', SeatedCalendar.one));
    final place = popover(tester);
    await calendar.dispatch(
      tester,
      const DeleteCalendarEvent(eventId: 'dentist'),
    );
    expect(title('dentist', SeatedCalendar.one), findsNothing);
    expect(popover(tester), place);
    await escape(tester);
    expect(calendar.popover, findsNothing);
  });

  group('the keys', () {
    bool inPopover(WidgetTester tester) =>
        FocusManager.instance.primaryFocus!.context!
            .findAncestorWidgetOfExactType<FormPopoverName>() !=
        null;

    testWidgets('go from the grid to its close button and back', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await calendar.pump(tester);
      await calendar.click(tester, title('dentist', SeatedCalendar.one));
      expect(calendar.gridHasKeys, isFalse);
      expect(inPopover(tester), isTrue);
      expect(
        tester
            .getSemantics(calendar.byId(SemanticsIds.eventDetailClose))
            .getSemanticsData()
            .flagsCollection
            .isFocused
            .toBoolOrNull(),
        isTrue,
      );
      expect(tester.getSemantics(find.byType(FormPopoverName)).label, 'Event');
      expect(
        find.semantics.byPredicate(
          (node) =>
              node.getSemanticsData().identifier ==
              SemanticsIds.calendarTitle('leg', june),
        ),
        findsNothing,
      );
      final before = calendar.state;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await calendar.settle(tester);
      expect(calendar.state, before);
      expect(calendar.popover, findsOneWidget);

      await escape(tester);
      expect(calendar.gridHasKeys, isTrue);
      semantics.dispose();
    });

    testWidgets('go round within it, over each of its controls once', (
      tester,
    ) async {
      await calendar.pump(tester);
      await calendar.click(tester, title('dentist', SeatedCalendar.one));
      final passed = [FocusManager.instance.primaryFocus];
      for (;;) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await calendar.frame(tester);
        final next = FocusManager.instance.primaryFocus;
        expect(inPopover(tester), isTrue);
        if (next == passed.first) break;
        expect(passed, isNot(contains(next)));
        passed.add(next);
      }
      expect(passed.length, greaterThan(2));
      expect(calendar.popover, findsOneWidget);
    });

    testWidgets('come back to the card that opened it', (tester) async {
      await calendar.pump(tester);
      bool onCard() =>
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<Card>() !=
          null;
      for (var i = 0; i < 60 && !onCard(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await calendar.frame(tester);
      }
      final keys = FocusManager.instance.primaryFocus;
      expect(onCard(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await calendar.settle(tester);
      expect(calendar.popover, findsOneWidget);
      expect(inPopover(tester), isTrue);
      await escape(tester);
      expect(FocusManager.instance.primaryFocus, keys);
    });
  });

  group('a message', () {
    const audience = ShareAudience(
      id: 'pair',
      displayName: 'Maria',
      members: [],
    );
    final change = ShareChange(sharedEvents: [SeatedCalendar.dentist]);
    final message = find.byType(OverlaySnackbarBody);

    Rect bar(WidgetTester tester) => tester.getRect(
      find.descendant(of: message, matching: find.byType(PhysicalModel)),
    );

    /// Expects a message that says [words] in the middle of what is left of
    /// the window from [start] on.
    void expectMessage(
      WidgetTester tester,
      String words, {
      required double start,
    }) {
      expect(
        find.descendant(of: message, matching: find.textContaining(words)),
        findsOneWidget,
      );
      expect(
        bar(tester).center.dx,
        moreOrLessEquals((start + wide.width) / 2, epsilon: 0.5),
      );
    }

    /// Saves the dentist's form as shared.
    Future<void> saveShared(WidgetTester tester) async {
      await calendar.click(tester, calendar.byId(SemanticsIds.eventDetailEdit));
      Navigator.of(
        tester.element(editor),
      ).pop(EventEditorSaved(SeatedCalendar.dentist, shared: true));
      await calendar.settle(tester);
      expect(editor, findsNothing);
      expect(calendar.details, findsOneWidget);
    }

    for (final hasPanel in [true, false]) {
      final where = hasPanel
          ? 'under a panel stands in the middle of the window'
          : 'beside a popover keeps clear of it';

      /// Where the room of the message starts, less the margin that ends it.
      /// This popover reaches down to it, and has more of the page after it.
      double startOf(WidgetTester tester) => hasPanel
          ? 0
          : popover(tester).right + ShellMetrics.popoverGap - AppSpacing.lg;

      Future<void> openDetails(WidgetTester tester) async {
        await calendar.pump(tester, day: june);
        if (hasPanel) {
          unawaited(
            AppNavigator.toCalendarOccurrence(
              day: SeatedCalendar.one,
              eventId: 'dentist',
            ),
          );
          await calendar.settle(tester);
        } else {
          await calendar.click(tester, title('dentist', SeatedCalendar.one));
        }
        expect(calendar.panel, hasPanel ? findsOneWidget : findsNothing);
        expect(calendar.popover, hasPanel ? findsNothing : findsOneWidget);
      }

      testWidgets('$where, and its Undo works there once that is gone', (
        tester,
      ) async {
        final share = FakeShareService(availability: const ShareReady(audience))
          ..nextChange = change;
        await calendar.relaunch(tester, share: share);
        await openDetails(tester);
        await saveShared(tester);
        expect(share.eventShares, [('dentist', true)]);
        expectMessage(tester, 'Sharing', start: startOf(tester));
        if (!hasPanel) {
          expect(bar(tester).overlaps(popover(tester)), isFalse);
        }

        final place = bar(tester);
        await escape(tester);
        expect(calendar.details, findsNothing);
        expect(bar(tester), place);
        await calendar.click(tester, calendar.byId(SemanticsIds.snackbarUndo));
        expect(share.eventShares.last, ('dentist', false));
      });

      testWidgets('that could not share $where', (tester) async {
        await calendar.relaunch(tester, share: FakeShareService());
        await openDetails(tester);
        await saveShared(tester);
        expectMessage(tester, "Sharing couldn't", start: startOf(tester));
      });
    }

    testWidgets("of a partner's event copied stands under the form it opened, "
        'and of one that has gone over the bare page', (tester) async {
      await calendar.makePartners(tester, 'leg');
      await calendar.pump(tester, day: june);
      await calendar.click(tester, title('leg', june));
      await calendar.click(tester, calendar.byId(SemanticsIds.sharedEventCopy));
      expect(
        find.descendant(of: calendar.panel, matching: editor),
        findsOneWidget,
      );
      expectMessage(tester, 'Copied', start: 0);
      await escape(tester);

      await calendar.click(tester, title('leg', june));
      await calendar.real(tester, () async {
        final db = await AppDatabase.getInstance();
        await db.sharedRowDao.writing(
          () => db.customStatement(
            "UPDATE calendar_events SET is_deleted = 1 WHERE id = 'leg'",
          ),
        );
        await (await CalendarEventService.getInstance()).reload();
      });
      await calendar.dispatch(tester, const RefreshCalendarView());
      expect(calendar.popover, findsNothing);
      expectMessage(
        tester,
        'no longer shares',
        start: calendar.shell.controller.contentStart.value,
      );
    });
  });
}

extension on Offset {
  Offset round() => Offset(dx.roundToDouble(), dy.roundToDouble());
}

Matcher _holds(Rect inner) => predicate<Rect>(
  (outer) =>
      outer.contains(inner.topLeft) &&
      outer.contains(inner.bottomRight - const Offset(1, 1)),
  'holds $inner',
);
