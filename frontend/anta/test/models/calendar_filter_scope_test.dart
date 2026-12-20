import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/calendar_filter_scope.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';

/// The scope's rules, without the sheet: the sheet's Apply puts the incoming
/// layers back whatever these return, so a widget test cannot see a rule that
/// changed a layer. The `calendar` answers are the plain calls the sheet made
/// before scopes existed; the `overview` answers keep or reset the layers as
/// §10.7 of `docs/calendar-linked-views-roadmap.md` says.
void main() {
  const calendar = CalendarFilterScope.calendar;
  const overview = CalendarFilterScope.overview;

  /// Every narrowing axis set, and every layer and the panel switch off their
  /// defaults.
  const both = CalendarGridFilters(
    hiddenCategoryIds: {'gym'},
    priorities: {1},
    eventType: AgendaEventType.recurring,
    timing: CalendarEventTiming.allDay,
    trackedOnly: true,
    missedOnly: true,
    hideEnded: true,
    showHolidays: false,
    showFasting: false,
    showMoney: false,
    panelShowsAll: true,
  );

  /// Only the layers and the panel switch off their defaults.
  const layersOnly = CalendarGridFilters(
    showHolidays: false,
    showMoney: false,
    panelShowsAll: true,
  );

  /// A preset with other narrowing and other layers than [both].
  const preset = CalendarGridFilters(
    priorities: {2},
    linkedNotesOnly: true,
    showFasting: false,
    panelShowsAll: true,
  );

  const samples = [both, layersOnly, preset, CalendarGridFilters.none];

  group('calendar scope answers as the plain calls did', () {
    test('compared is the lens', () {
      for (final filters in samples) {
        expect(calendar.compared(filters), filters.lens);
      }
    });

    test('narrows is not empty, a layer that is off included', () {
      for (final filters in samples) {
        expect(calendar.narrows(filters), !filters.isEmpty);
      }
      expect(calendar.narrows(layersOnly), isTrue);
    });

    test('applied is the preset\'s lens over the current panel switch', () {
      for (final current in samples) {
        expect(
          calendar.applied(preset, current),
          preset.lens.copyWith(panelShowsAll: current.panelShowsAll),
        );
      }
    });

    test('stored is the draft\'s lens', () {
      for (final draft in samples) {
        expect(calendar.stored(draft), draft.lens);
      }
    });

    test('updated is the draft\'s lens, whatever the base holds', () {
      for (final draft in samples) {
        expect(calendar.updated(preset, draft), draft.lens);
      }
    });

    test('cleared is the draft\'s cleared()', () {
      for (final draft in samples) {
        expect(calendar.cleared(draft), draft.cleared());
      }
    });
  });

  group('overview scope', () {
    test('compared is the narrowing axes: layers and the panel switch out', () {
      expect(overview.compared(both), both.narrowingAxes);
      expect(overview.compared(layersOnly), CalendarGridFilters.none);
      expect(
        overview.compared(both),
        overview.compared(
          both.copyWith(
            showHolidays: true,
            showFasting: true,
            showMoney: true,
            panelShowsAll: false,
          ),
        ),
      );
    });

    test('narrows only on a narrowing axis', () {
      expect(overview.narrows(both), isTrue);
      expect(overview.narrows(layersOnly), isFalse);
      expect(overview.narrows(CalendarGridFilters.none), isFalse);
      expect(
        overview.narrows(const CalendarGridFilters(missedOnly: true)),
        isTrue,
      );
    });

    test('applied takes the preset\'s narrowing and keeps the current '
        'layers and panel switch', () {
      final result = overview.applied(preset, both);
      expect(result.narrowingAxes, preset.narrowingAxes);
      expect(result.showHolidays, isFalse);
      expect(result.showFasting, isFalse);
      expect(result.showMoney, isFalse);
      expect(result.panelShowsAll, isTrue);

      // The preset's own layers reach nothing.
      final overDefaults = overview.applied(preset, CalendarGridFilters.none);
      expect(overDefaults, preset.narrowingAxes);
    });

    test('applied of a preset that narrows nothing clears the narrowing '
        'and keeps the layers (T)', () {
      expect(
        overview.applied(layersOnly, both),
        both.withNarrowingAxesOf(CalendarGridFilters.none),
      );
      expect(
        overview.applied(layersOnly, CalendarGridFilters.none),
        CalendarGridFilters.none,
      );
    });

    test('stored is the narrowing axes with Also show at its defaults', () {
      final stored = overview.stored(both);
      expect(stored, both.narrowingAxes);
      expect(stored.showHolidays, isTrue);
      expect(stored.showFasting, isTrue);
      expect(stored.showMoney, isTrue);
      expect(stored.panelShowsAll, isFalse);
    });

    test('updated writes the draft\'s narrowing over the base\'s Also show, '
        'as a lens', () {
      final updated = overview.updated(preset, both);
      expect(updated.narrowingAxes, both.narrowingAxes);
      // The base's layers, never the draft's.
      expect(updated.showHolidays, isTrue);
      expect(updated.showFasting, isFalse);
      expect(updated.showMoney, isTrue);
      // A lens: the panel switch is never stored.
      expect(updated.panelShowsAll, isFalse);
    });

    test('cleared turns every narrowing axis off and keeps the layers and '
        'the panel switch', () {
      expect(overview.cleared(both), layersOnly.copyWith(showFasting: false));
      expect(overview.cleared(layersOnly), layersOnly);
      expect(overview.narrows(overview.cleared(both)), isFalse);
    });
  });
}
