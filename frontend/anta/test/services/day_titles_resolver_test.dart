import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_colors.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/fasting_calendar.dart';
import 'package:anta/constants/public_holidays.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/share_settings.dart';
import 'package:anta/services/day_bars_resolver.dart';
import 'package:anta/services/day_titles_resolver.dart';
import 'package:anta/services/note_money_ledger_service.dart';

/// What a cell with titles says of its day, and that it says it by the rules
/// the bars go by: the same page draws either.
void main() {
  final en = AppLocalizationsEn();
  // A Saturday and no holiday, so that a weekend's bar would show.
  final day = DateTime.utc(2025, 6, 14);
  const own = 0xFF8E24AA;

  CalendarEvent event(
    String id, {
    int? startMinute,
    int? colorValue,
    String? noteId,
    bool tracksPresence = false,
    bool? showInDayRail,
    bool fromPartner = false,
  }) => CalendarEvent(
    id: id,
    title: 'Event $id',
    categoryId: 'gym',
    startDate: day,
    rule: const OneTimeRecurrence(),
    time: startMinute == null ? null : EventTime(startMinute: startMinute),
    colorValue: colorValue,
    noteId: noteId,
    tracksPresence: tracksPresence,
    showInDayRail: showInDayRail,
    fromPartner: fromPartner,
  );

  DayTitles resolve(
    List<CalendarEvent> events, {
    DateTime? on,
    CalendarMissedDisplay missed = CalendarMissedDisplay.faded,
    bool layers = true,
    PartnerLook? partner,
  }) => DayTitlesResolver.defaults(
    en,
    missedDisplay: missed,
    showHolidays: layers,
    showFasting: layers,
    showMoney: layers,
    partner: partner,
  ).resolve(on ?? day, events);

  void miss(String id) => EventPresence.updateCache(
    byEvent: {
      id: {day: PresenceStatus.missed},
    },
  );

  setUp(EventPresence.resetCache);
  tearDown(() {
    EventPresence.resetCache();
    FastingCalendar.resetConfiguration();
    PublicHolidays.resetCache();
    NoteMoneyLedgerService.reset();
  });

  test('names every event, in the order they arrive in', () {
    final events = [
      event('late', startMinute: 20 * 60),
      event('allDay'),
      event('early', startMinute: 6 * 60),
    ];
    expect([for (final title in resolve(events).titles) title.event], events);
  });

  test('gives each the colour of its bar: its own, else its category\'s', () {
    final events = [event('own', colorValue: own), event('category')];
    expect(
      [for (final title in resolve(events).titles) title.color],
      [const Color(own), CalendarCategories.resolve('gym').color],
    );
    expect(
      [for (final title in resolve(events).titles) title.color],
      [
        for (final bar in const EventDayBarProvider().barsFor(day, events))
          bar.color,
      ],
    );
  });

  test('says which was missed, in its colour at full strength', () {
    miss('gone');
    final titles = resolve([
      event('gone', tracksPresence: true, colorValue: own),
      event('kept', tracksPresence: true),
      event('untracked'),
    ]).titles;
    expect([for (final title in titles) title.missed], [true, false, false]);
    expect(titles.first.color, const Color(own));
  });

  test('leaves out what was missed where such a day draws nothing', () {
    miss('gone');
    final titles = resolve([
      event('gone', tracksPresence: true),
      event('kept', tracksPresence: true),
    ], missed: CalendarMissedDisplay.hidden).titles;
    expect([for (final title in titles) title.event.id], ['kept']);
  });

  test('names what the day rail draws, which has no bar', () {
    final events = [event('rail', tracksPresence: true, showInDayRail: true)];
    expect(
      const EventDayBarProvider(railActive: true).barsFor(day, events),
      isEmpty,
    );
    expect(resolve(events).titles.single.event.id, 'rail');
  });

  for (final look in ShareEventLook.values) {
    test('says whose an event is in the look ${look.name}, and draws a '
        "partner's by its outline in the outlined one alone", () {
      final [theirs, mine] = resolve([
        event('theirs', fromPartner: true),
        event('mine'),
      ], partner: PartnerLook(look: look, name: 'Ana')).titles;
      expect(theirs.partnerLabel, 'From Ana');
      expect(theirs.hollow, look == ShareEventLook.outlined);
      expect(mine.partnerLabel, isNull);
      expect(mine.hollow, isFalse);
    });
  }

  test('gives a holiday its own name and no bar, and none of it without the '
      'layer', () {
    final newYear = DateTime.utc(2025);
    final shown = resolve(const [], on: newYear);
    expect(
      shown.holiday,
      PublicHolidays.labelOf(PublicHolidays.holidayOn(newYear)!, en),
    );
    expect(shown.bars, isEmpty);
    expect(resolve(const [], on: newYear, layers: false).holiday, isNull);
  });

  test('has fasting drawn as a bar and the money of the day under the titles, '
      'no weekend, and none of it without the layers', () {
    FastingCalendar.configure(
      traditions: const {FastingTradition.orthodox},
      appearance: const FastingAppearance().withStyle(
        FastingTradition.orthodox,
        const FastingTraditionStyle(style: FastingDisplayStyle.bar),
      ),
    );
    // In the Apostles' Fast of 2025.
    final fast = DateTime.utc(2025, 6, 20);
    expect(FastingCalendar.on(fast), isNotEmpty);
    expect(resolve(const [], on: fast).bars.single.key, startsWith('fasting:'));

    NoteMoneyLedgerService.seedForTesting({
      'n1': (balance: -500, net: -500, title: 'Shop', fromPartner: false),
    });
    final events = [event('shop', noteId: 'n1')];
    expect(resolve(events).bars.single.color, CalendarColors.moneyNegative);
    expect(resolve(events, layers: false).bars, isEmpty);
    expect(resolve(events, layers: false).titles, hasLength(1));
  });

  test('has nothing for an empty day, and allocates nothing for it', () {
    expect(resolve(const []), same(DayTitles.empty));
  });
}
