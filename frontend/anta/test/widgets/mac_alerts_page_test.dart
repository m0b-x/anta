import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/sync/sync_bloc.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/event_digests.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/app_permission.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/event_digest.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/models/share_settings.dart';
import 'package:anta/models/sync_binding.dart';
import 'package:anta/pages/alerts_page.dart';
import 'package:anta/pages/calendar_page.dart';
import 'package:anta/services/alert_gateway.dart';
import 'package:anta/services/alert_scheduler.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/digest_editor_sheet.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/list_column_body.dart';
import 'package:anta/widgets/mac_alerts_list.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:anta/widgets/user_avatar.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../services/pairing_support.dart';
import '../services/permission_support.dart';
import '../support/fake_alert_delivery.dart';
import '../support/mac_layout_variant.dart';
import 'support/alert_settings_robot.dart';
import 'support/alert_sheet_robot.dart';
import 'support/layout_errors.dart';
import 'support/seated_alerts_harness.dart';
import 'support/shell_harness.dart';

/// Says what it is told to, in place of an account and an engine.
class _ToldSyncBloc extends SyncBloc {
  _ToldSyncBloc({required super.authService});

  void show(SyncState state) => emit(state);
}

class _Dispatched extends BlocObserver {
  final List<Object?> events = [];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    events.add(event);
  }
}

const _bound = SyncStatus(
  binding: SyncBinding(spaceId: 's', ownerUid: 'uid-a', accountUid: 'uid-a'),
);

/// The Alerts page as a Mac has it, which rings nothing: `MacAlertsList` under
/// the page that feeds it. What the phone draws is `alerts_page_test.dart`'s.
void main() {
  late _Dispatched dispatched;
  late BlocObserver before;

  // Ahead of the harness's own set-up: a bloc keeps the observer it was made
  // under.
  setUp(() {
    before = Bloc.observer;
    Bloc.observer = dispatched = _Dispatched();
  });
  tearDown(() => Bloc.observer = before);

  final alerts = SeatedAlerts.register();
  final l10n = AppLocalizationsEn();

  // Real glyphs: the time's column and the notice are measured.
  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  Future<void> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool boldText = false,
  }) async {
    useMacLayout(tester, surface: surface);
    await tester.pumpWidget(
      alerts.underBloc(
        alerts.shell.app(
          locale: locale,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(zoom), boldText: boldText),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump();
    await alerts.open(tester);
  }

  Finder row(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byType(ContentRowShell),
  );

  Finder inRow(String title, Finder what) =>
      find.descendant(of: row(title).first, matching: what);

  Switch switchOf(WidgetTester tester, String title) =>
      tester.widget<Switch>(inRow(title, find.byType(Switch)));

  Color? inkOf(WidgetTester tester, Finder text) =>
      tester.widget<Text>(text).style?.color;

  ColorScheme colorsOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(MacAlertsList))).colorScheme;

  Finder count(int upcoming) => find.text('$upcoming upcoming');

  /// Lets the bloc end a write and the page read what it left. The bloc was
  /// made outside the test's clock and a held write inside it, so the two take
  /// turns.
  Future<void> landed(WidgetTester tester) async {
    for (var turn = 0; turn < 3; turn++) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
    }
  }

  /// An app with sync and nobody signed in, whose notice leads to its page.
  void signOut() {
    final auth = FakeAuthService();
    GetIt.I.registerFactory<SyncBloc>(() => SyncBloc(authService: auth));
    addTearDown(() async {
      await auth.dispose();
      await GetIt.I.reset();
    });
  }

  group('the notice', () {
    late _ToldSyncBloc sync;

    void registerSync() {
      final auth = FakeAuthService(user: userA);
      GetIt.I.registerFactory<SyncBloc>(
        () => sync = _ToldSyncBloc(authService: auth),
      );
      addTearDown(() async {
        await auth.dispose();
        await GetIt.I.reset();
      });
    }

    final rings = find.text(l10n.alertsMacNotice);
    final ringsOnceSyncIsOn = find.text(l10n.alertsMacNoticeNoSync);

    for (final (name, state, reaches, offers) in const [
      (
        'with an account, its status not read yet, the phone rings',
        SyncSignedIn(userA),
        true,
        false,
      ),
      (
        'with this database in sync the phone rings',
        SyncSignedIn(userA, status: _bound, statusRead: true),
        true,
        false,
      ),
      (
        'signed out it rings once sync is on, and the way there is beside it',
        SyncSignedOut(),
        false,
        true,
      ),
      (
        'with an account and no sync of this database it is the same',
        SyncSignedIn(userA, statusRead: true),
        false,
        true,
      ),
      (
        'where sync cannot run there is no way to it',
        SyncUnavailable(),
        false,
        false,
      ),
    ]) {
      testWidgets(name, (tester) async {
        registerSync();
        await pump(tester);
        sync.show(state);
        await tester.pump();
        await tester.pump();

        expect(rings, reaches ? findsOneWidget : findsNothing);
        expect(ringsOnceSyncIsOn, reaches ? findsNothing : findsOneWidget);
        expect(
          byId(SemanticsIds.alertsNoticeSync),
          offers ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('where no sync is known of the phone rings', (tester) async {
      await pump(tester);

      expect(rings, findsOneWidget);
      expect(byId(SemanticsIds.alertsNoticeSync), findsNothing);
    });

    testWidgets('its way leads to Sync & sharing, and as it comes nothing '
        'under it moves', (tester) async {
      registerSync();
      await pump(tester);
      final digests = find.text('DIGESTS');
      final top = tester.getTopLeft(digests);
      final text = tester.getTopLeft(rings);

      sync.show(const SyncSignedOut());
      await tester.pump();
      await tester.pump();
      expect(tester.getTopLeft(digests), top);
      expect(tester.getTopLeft(ringsOnceSyncIsOn), text);

      await tester.tap(byId(SemanticsIds.alertsNoticeSync));
      expect(
        (alerts.shell.routes.pushed.last as SettingsPanelRoute).pages.section,
        const NavDestination(NavDestinationKind.syncSettings),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('it scrolls away with the list, and a line comes under the '
        'bar', (tester) async {
      alerts.entries = [
        for (var day = 3; day < 20; day++)
          SeatedAlerts.entry(SeatedAlerts.event('e$day', 'Event $day', day, 7)),
      ];
      await pump(tester);
      final line = find.descendant(
        of: find.byType(ScrollEdge),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is ColoredBox &&
              widget.color == colorsOf(tester).rowDivider &&
              widget.child is SizedBox,
        ),
      );
      expect(line, findsNothing);

      // Over the empty part beside the column, where the wheel works as well.
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(1200, 400),
          scrollDelta: Offset(0, 200),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(rings.hitTestable(), findsNothing);
      expect(line, findsOneWidget);
    });
  });

  group('the count under the title', () {
    /// Two that are on, one that is off, and a digest that sends twice.
    void fourOfFive() {
      EventDigests.updateCache(const [SeatedAlerts.nextDays]);
      alerts
        ..entries = [
          SeatedAlerts.entry(SeatedAlerts.tea),
          SeatedAlerts.entry(
            SeatedAlerts.legDay,
            alert: SeatedAlerts.alert(SeatedAlerts.legDay, enabled: false),
          ),
          SeatedAlerts.entry(
            SeatedAlerts.shift,
            alert: SeatedAlerts.inherited(SeatedAlerts.shift),
          ),
        ]
        ..sendings = [
          SeatedAlerts.sending(SeatedAlerts.nextDays, SeatedAlerts.at(2, 21)),
          SeatedAlerts.sending(SeatedAlerts.nextDays, SeatedAlerts.at(3, 21)),
        ];
    }

    Finder digestSwitch() =>
        byId(SemanticsIds.alertsDigestSwitch(SeatedAlerts.nextDays.id));

    testWidgets('is of what is listed and on, a partner\'s and a digest\'s '
        'sendings with it, and follows a switch once it is stored', (
      tester,
    ) async {
      fourOfFive();
      await pump(tester);
      expect(count(4), findsOneWidget);

      var write = alerts.heldWrite = Completer<void>();
      await tester.tap(inRow('Leg day', find.byType(Switch)));
      await tester.pump();
      expect(switchOf(tester, 'Leg day').value, isTrue);
      expect(count(4), findsOneWidget);
      expect(alerts.reads, 1);

      write.complete();
      await landed(tester);
      expect(alerts.reads, 2);
      expect(switchOf(tester, 'Leg day').value, isTrue);
      expect(count(5), findsOneWidget);

      // Off, a digest sends nothing: its rows under the days go at once, and
      // the count once that is stored.
      write = alerts.heldWrite = Completer<void>();
      await tester.tap(digestSwitch());
      await tester.pump();
      expect(find.text('Next days'), findsOneWidget);
      expect(count(5), findsOneWidget);

      write.complete();
      await landed(tester);
      expect(alerts.reads, 3);
      expect(find.text('Next days'), findsOneWidget);
      expect(count(3), findsOneWidget);
    });

    testWidgets('stays at what is stored where a switch\'s write fails', (
      tester,
    ) async {
      fourOfFive();
      await pump(tester);

      alerts.failsToWrite = true;
      await tester.tap(inRow('Leg day', find.byType(Switch)));
      await tester.tap(digestSwitch());
      await tester.pump();
      expect(switchOf(tester, 'Leg day').value, isTrue);
      expect(find.text('Next days'), findsOneWidget);

      // Both are back with the failure, and no look is waited for.
      await landed(tester);
      expect(alerts.reads, 1);
      expect(switchOf(tester, 'Leg day').value, isFalse);
      expect(find.text('Next days'), findsNWidgets(3));
      expect(count(4), findsOneWidget);
    });

    testWidgets('is not said before the rows are read, and the title does not '
        'move as it comes', (tester) async {
      alerts.heldBack = Completer<void>();
      await pump(tester);
      final title = byId(SemanticsIds.settingsBarAlerts);
      final place = tester.getRect(title);
      expect(find.textContaining('upcoming'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(MacAlertsList), findsNothing);

      alerts.heldBack!.complete();
      await tester.pump();
      await tester.pump();
      expect(count(0), findsOneWidget);
      expect(tester.getRect(title), place);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('a row', () {
    testWidgets('switched off is dimmed, readable, as high as it was, and '
        'there to be switched on', (tester) async {
      alerts.entries = [SeatedAlerts.entry(SeatedAlerts.legDay)];
      await pump(tester);
      final colors = colorsOf(tester);
      final off = colors.onSurface.withValues(
        alpha: FormMetrics.switchedOffTextAlpha,
      );
      final title = find.text('Leg day');
      final second = find.text('10 min before');
      final time = find.text('5:50 PM');
      double markAlpha() => tester
          .widget<Opacity>(inRow('Leg day', find.byType(Opacity)).first)
          .opacity;
      final height = tester.getSize(row('Leg day')).height;
      expect(
        [
          for (final text in [time, title, second]) inkOf(tester, text),
        ],
        [colors.onSurface, colors.onSurface, colors.onSurfaceVariant],
      );
      expect(markAlpha(), 1);

      await tester.tap(inRow('Leg day', find.byType(Switch)));
      await tester.pump();

      expect(switchOf(tester, 'Leg day').value, isFalse);
      expect(
        [
          for (final text in [time, title, second]) inkOf(tester, text),
        ],
        [off, off, off],
      );
      expect(markAlpha(), FormMetrics.switchedOffOpacity);
      expect(tester.getSize(row('Leg day')).height, height);
      final toggle = dispatched.events.whereType<ToggleEventAlert>().single;
      expect(toggle.eventId, 'leg');
      expect(toggle.enabled, isFalse);
      // A click on the switch is no click on the row.
      expect(alerts.shell.controller.revision, 1);
    });

    testWidgets('keeps the switch as it was pressed when a look that began '
        'before the press ends after it', (tester) async {
      EventDigests.updateCache(const [SeatedAlerts.nextDays]);
      alerts.entries = [SeatedAlerts.entry(SeatedAlerts.legDay)];
      await pump(tester);

      final look = alerts.heldBack = Completer<void>();
      AlertScheduler.registryRevision.value++;
      await tester.pump();
      expect(alerts.reads, 2);

      final write = alerts.heldWrite = Completer<void>();
      await tester.tap(inRow('Leg day', find.byType(Switch)));
      await tester.tap(inRow('Next days', find.byType(Switch)));
      await tester.pump();
      look.complete();
      await tester.pump();
      await tester.pump();
      expect(switchOf(tester, 'Leg day').value, isFalse);
      expect(switchOf(tester, 'Next days').value, isFalse);
      expect(alerts.reads, 2);

      write.complete();
      await landed(tester);
      expect(switchOf(tester, 'Leg day').value, isFalse);
      expect(switchOf(tester, 'Next days').value, isFalse);
      expect(alerts.reads, greaterThan(2));
    });

    testWidgets('keeps the switch as it was pressed through every look until '
        'its write has landed, and is the store\'s again after', (
      tester,
    ) async {
      EventDigests.updateCache(const [SeatedAlerts.nextDays]);
      alerts
        ..entries = [
          SeatedAlerts.entry(SeatedAlerts.legDay),
          SeatedAlerts.entry(
            SeatedAlerts.swim,
            alert: SeatedAlerts.inherited(SeatedAlerts.swim),
          ),
        ]
        ..hold([SeatedAlerts.swim]);
      await pump(tester);
      const titles = ['Leg day', 'Swim', 'Next days'];
      List<bool> positions() => [
        for (final title in titles) switchOf(tester, title).value,
      ];
      Future<void> look() async {
        AlertScheduler.registryRevision.value++;
        await tester.pump();
        await tester.pump();
      }

      // An event's own write waits in this harness for good.
      final write = alerts.heldWrite = Completer<void>();
      for (final title in titles) {
        await tester.tap(inRow(title, find.byType(Switch)));
      }
      await tester.pump();
      expect(positions(), [false, false, false]);
      await look();
      await look();
      expect(alerts.reads, 3);
      expect(positions(), [false, false, false]);

      write.complete();
      await landed(tester);
      expect(positions(), [false, false, false]);

      // Switched on again elsewhere: no press is left to hide it.
      EventDigests.updateCache(const [SeatedAlerts.nextDays]);
      EventAlerts.updateCache(
        byEvent: {
          'leg': [SeatedAlerts.alert(SeatedAlerts.legDay)],
        },
      );
      await look();
      expect(positions(), [true, false, true]);
    });

    testWidgets('keeps a later press where the write of an earlier one '
        'fails', (tester) async {
      alerts.entries = [SeatedAlerts.entry(SeatedAlerts.legDay)];
      await pump(tester);
      final toggle = inRow('Leg day', find.byType(Switch));

      final first = alerts.heldWrite = Completer<void>();
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(toggle);
      await tester.pump();
      alerts.heldWrite = Completer<void>();
      await tester.tap(toggle);
      await tester.pump();

      alerts.failsToWrite = true;
      first.complete();
      await landed(tester);
      expect(switchOf(tester, 'Leg day').value, isFalse);
    });

    testWidgets('fills as the pointer is anywhere over it, its switch too', (
      tester,
    ) async {
      alerts.entries = [SeatedAlerts.entry(SeatedAlerts.legDay)];
      await pump(tester);
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await pointer.addPointer(location: Offset.zero);
      addTearDown(pointer.removePointer);
      final hover = Theme.of(
        tester.element(find.byType(MacAlertsList)),
      ).hoverColor;
      Finder fill() => inRow(
        'Leg day',
        find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == hover,
        ),
      );
      final whole = tester.getSize(inRow('Leg day', find.byType(FocusRing)));

      for (final over in [
        find.text('Leg day'),
        inRow('Leg day', find.byType(Switch)),
      ]) {
        await pointer.moveTo(tester.getCenter(over));
        await tester.pump();
        expect(tester.getSize(fill()), whole);
      }

      await pointer.moveTo(tester.getCenter(find.text('Today')));
      await tester.pump();
      expect(fill(), findsNothing);
    });

    testWidgets('opens its day in the Calendar', (tester) async {
      alerts.entries = [SeatedAlerts.entry(SeatedAlerts.legDay)];
      await pump(tester);

      await tester.tap(find.text('Leg day'));

      final page = alerts.shell.controller
          .stackOf(alerts.shell.controller.landed!)
          .last
          .page;
      expect(page, isA<CalendarPage>());
      expect((page as CalendarPage).initialDay, SeatedAlerts.legDay.startDate);
      expect(page.initialEventId, 'leg');
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('of an event that goes once it rang says so, a partner\'s '
        'does not: that flag is theirs', (tester) async {
      alerts.entries = [
        SeatedAlerts.entry(SeatedAlerts.tea),
        SeatedAlerts.entry(SeatedAlerts.shift.copyWith(removeAfterAlert: true)),
      ];
      await pump(tester);

      expect(
        inRow('Tea timer', find.text('10 min before · removed after it rings')),
        findsOneWidget,
      );
      expect(inRow('Night shift', find.text('10 min before')), findsOneWidget);
    });

    testWidgets('with its category\'s alert says from where, and its switch '
        'is the event\'s', (tester) async {
      alerts
        ..hold([SeatedAlerts.swim])
        ..entries = [
          SeatedAlerts.entry(
            SeatedAlerts.swim,
            alert: SeatedAlerts.inherited(SeatedAlerts.swim),
          ),
        ];
      await pump(tester);
      expect(find.text('30 min before · From Gym'), findsOneWidget);

      await tester.tap(inRow('Swim', find.byType(Switch)));
      await tester.pump();

      expect(switchOf(tester, 'Swim').value, isFalse);
      final update = dispatched.events.whereType<UpdateCalendarEvent>().single;
      expect(update.event.categoryAlerts, isFalse);
      expect(dispatched.events.whereType<ToggleEventAlert>(), isEmpty);
    });

    testWidgets('of a partner\'s event with my category\'s alert has a switch '
        'that stays, and takes its own click', (tester) async {
      alerts.entries = [
        SeatedAlerts.entry(
          SeatedAlerts.shift.copyWith(categoryAlerts: false),
          alert: SeatedAlerts.inherited(SeatedAlerts.shift),
        ),
      ];
      await pump(tester);
      expect(switchOf(tester, 'Night shift').value, isTrue);
      expect(switchOf(tester, 'Night shift').onChanged, isNull);

      await tester.tap(
        inRow('Night shift', find.byType(Switch)),
        warnIfMissed: false,
      );
      await tester.pump();

      expect(dispatched.events.whereType<UpdateCalendarEvent>(), isEmpty);
      expect(alerts.shell.controller.revision, 1);
    });

    testWidgets('of a digest nothing here can read has nothing behind it', (
      tester,
    ) async {
      EventDigests.updateCache([
        EventDigest.fromRow(
          id: 'later',
          name: 'Later',
          payload: '{"cadence":"hourly"}',
        ),
      ]);
      await pump(tester);

      expect(find.text(l10n.digestUnreadable), findsOneWidget);
      expect(switchOf(tester, 'Later').onChanged, isNull);
      expect(
        tester.widget<InkWell>(inRow('Later', find.byType(InkWell))).onTap,
        isNull,
      );
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.byType(DigestEditorSheet), findsNothing);
    });
  });

  group('a partner\'s mark', () {
    setUp(() => alerts.entries = [SeatedAlerts.entry(SeatedAlerts.shift)]);

    testWidgets('is a ring of 20 around the glyph, told from the group it '
        'stands on', (tester) async {
      await pump(tester);

      final glyph = inRow(
        'Night shift',
        find.byIcon(Icons.fitness_center_rounded),
      );
      expect(tester.widget<Icon>(glyph).size, RowMetrics.alertRingIconSize);
      final ring = find.ancestor(
        of: glyph,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(tester.getSize(ring), const Size.square(20));
      final border =
          (tester.widget<DecoratedBox>(ring).decoration as BoxDecoration)
              .border!;
      expect(border.top.width, FormMetrics.shareOutlineWidth);
      expect(
        border.top.color,
        MarkerContrast.atLeast(
          Color(SeatedAlerts.gym.colorValue),
          colorsOf(tester).rowGroup,
        ),
      );
    });

    testWidgets('is their face by the setting, as large', (tester) async {
      alerts.partnerLook = const PartnerLook(look: ShareEventLook.avatar);
      await pump(tester);

      expect(
        tester.getSize(inRow('Night shift', find.byType(UserAvatar))),
        const Size.square(20),
      );
    });

    testWidgets('is none where theirs are drawn like mine', (tester) async {
      alerts.partnerLook = const PartnerLook(look: ShareEventLook.plain);
      await pump(tester);

      final glyph = inRow(
        'Night shift',
        find.byIcon(Icons.fitness_center_rounded),
      );
      expect(tester.widget<Icon>(glyph).size, RowMetrics.glyphSize);
    });
  });

  testWidgets('neither the history nor the permissions are read', (
    tester,
  ) async {
    final gateway = FakePermissionGateway(
      statuses: {AppPermission.notifications: PermissionStatus.denied},
    );
    alerts
      ..entries = [SeatedAlerts.entry(SeatedAlerts.legDay)]
      ..permissions = permissionServiceOver(gateway);
    await pump(tester);

    expect(alerts.historyReads, 0);
    expect(gateway.statusReads, 0);
    expect(
      find.descendant(
        of: find.byType(AlertsPage),
        matching: find.text(l10n.alertsRecent),
      ),
      findsNothing,
    );
    expect(find.text(l10n.alertsNotificationsOffBanner), findsNothing);
    expect(inRow('Leg day', find.byType(Switch)), findsOneWidget);
  });

  group('as the time of a row passes', () {
    /// Tea at ten to nine, on a day with nothing else, and two a day later.
    void threeAlerts() => alerts.entries = [
      SeatedAlerts.entry(SeatedAlerts.tea),
      SeatedAlerts.entry(SeatedAlerts.swim),
      SeatedAlerts.entry(SeatedAlerts.shift),
    ];

    testWidgets('it leaves, its day with it, the count falls, and the rows '
        'are read once more', (tester) async {
      threeAlerts();
      await pump(tester);
      expect(count(3), findsOneWidget);

      await tester.pump(const Duration(minutes: 49));
      expect(find.text('Tea timer'), findsOneWidget);
      expect(alerts.reads, 1);

      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(find.text('Tea timer'), findsNothing);
      expect(find.text('Today'), findsNothing);
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(count(2), findsOneWidget);
      expect(alerts.reads, 2);

      // The next is the next one's, ten to seven a day on, past one midnight.
      await tester.pump(const Duration(hours: 21, minutes: 59));
      expect(alerts.reads, 3);
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(alerts.reads, 4);
      expect(find.text('Swim'), findsNothing);
      expect(count(1), findsOneWidget);
    });

    testWidgets('a digest says its next one', (tester) async {
      EventDigests.updateCache(const [SeatedAlerts.nextDays]);
      alerts.sendings = [
        SeatedAlerts.sending(SeatedAlerts.nextDays, SeatedAlerts.at(2, 21)),
        SeatedAlerts.sending(SeatedAlerts.nextDays, SeatedAlerts.at(3, 21)),
      ];
      await pump(tester);
      expect(find.text('Daily at 9:00 PM · next Mon, Jun 2'), findsOneWidget);

      await tester.pump(const Duration(hours: 13));
      await tester.pump();
      expect(find.text('Daily at 9:00 PM · next Tue, Jun 3'), findsOneWidget);
      expect(count(1), findsOneWidget);
    });

    testWidgets('behind another page nothing runs, and what passed has left '
        'as the page is back', (tester) async {
      threeAlerts();
      await pump(tester);
      final over = alerts.shell.cover(const StubPage('over'));
      await tester.pump();

      await tester.pump(const Duration(hours: 2));
      expect(alerts.reads, 1);

      unawaited(
        alerts.shell.controller.leaveTop(alerts.shell.controller.landed!),
      );
      await tester.pump();
      await tester.pump();
      expect(over.left, completes);
      expect(find.text('Tea timer'), findsNothing);
      expect(count(2), findsOneWidget);
      expect(alerts.reads, 2);
    });

    void become(WidgetTester tester, List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);

    testWidgets('a Mac that slept over it looks as its window is in front '
        'again', (tester) async {
      threeAlerts();
      await pump(tester);

      become(tester, const [AppLifecycleState.inactive]);
      alerts.slept = const Duration(hours: 2);
      become(tester, const [AppLifecycleState.resumed]);
      await tester.pump();
      await tester.pump();
      expect(alerts.reads, 2);
      expect(find.text('Tea timer'), findsNothing);
      expect(count(2), findsOneWidget);
    });

    testWidgets('and as it is in view again behind another app\'s', (
      tester,
    ) async {
      threeAlerts();
      await pump(tester);
      addTearDown(() => become(tester, const [AppLifecycleState.resumed]));

      become(tester, const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]);
      alerts.slept = const Duration(hours: 2);
      become(tester, const [AppLifecycleState.inactive]);
      await tester.pump();
      await tester.pump();
      expect(alerts.reads, 2);
      expect(find.text('Tea timer'), findsNothing);
      expect(count(2), findsOneWidget);
    });

    testWidgets('behind another page the window\'s return reads nothing, and '
        'the page\'s own reads once', (tester) async {
      threeAlerts();
      await pump(tester);
      alerts.shell.cover(const StubPage('over'));
      await tester.pump();

      become(tester, const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]);
      alerts.slept = const Duration(hours: 2);
      become(tester, const [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pump();
      expect(alerts.reads, 1);

      unawaited(
        alerts.shell.controller.leaveTop(alerts.shell.controller.landed!),
      );
      await tester.pump();
      await tester.pump();
      expect(alerts.reads, 2);
      expect(count(2), findsOneWidget);
    });

    testWidgets('at midnight the days are named anew', (tester) async {
      alerts.entries = [
        SeatedAlerts.entry(
          SeatedAlerts.swim,
          alert: SeatedAlerts.alert(SeatedAlerts.swim, offsetMinutes: 30),
        ),
      ];
      await pump(tester);

      await tester.pump(const Duration(hours: 15, minutes: 59));
      expect(find.text('6:30 AM'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(alerts.reads, 1);

      await tester.pump(const Duration(minutes: 2));
      await tester.pump();
      expect(find.text('6:30 AM'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Tomorrow'), findsNothing);
      expect(alerts.reads, 2);
    });

    testWidgets('a look that fails keeps the rows, and the next one comes', (
      tester,
    ) async {
      EventDigests.updateCache(const [SeatedAlerts.nextDays]);
      threeAlerts();
      alerts.sendings = [
        SeatedAlerts.sending(SeatedAlerts.nextDays, SeatedAlerts.at(2, 21)),
      ];
      await pump(tester);
      expect(count(4), findsOneWidget);

      alerts.failsToRead = true;
      await tester.pump(const Duration(minutes: 50));
      await tester.pump();
      expect(alerts.reads, 2);
      expect(find.text('Tea timer'), findsNothing);
      expect(find.text('Swim'), findsOneWidget);
      expect(count(3), findsOneWidget);

      await tester.pump(const Duration(hours: 12, minutes: 10));
      await tester.pump();
      expect(alerts.reads, 3);
      expect(count(2), findsOneWidget);

      alerts.failsToRead = false;
      await tester.pump(const Duration(hours: 3));
      await tester.pump();
      expect(alerts.reads, 4);
      expect(count(2), findsOneWidget);
    });

    testWidgets('a first look that fails shows a list with nothing in it', (
      tester,
    ) async {
      alerts.failsToRead = true;
      threeAlerts();
      await pump(tester);

      expect(count(0), findsOneWidget);
      expect(find.byType(ColumnEmptyState), findsOneWidget);
    });
  });

  testWidgets('the all-day default, moved in Settings over the page, moves the '
      'times it lists behind the panel', (tester) async {
    SettingsService.reset();
    final db = (await tester.runAsync(openTestDatabase))!;
    SettingsService.forTesting(db);
    bindAlertDelivery(canDeliver: false);
    AlertScheduler.forTesting(
      db: db,
      gateway: const NoOpAlertGateway(),
      databaseName: 'test',
    );
    addTearDown(() async {
      SettingsService.reset();
      EventAlerts.configureDefaultDayMinute(null);
      await db.close();
    });
    alerts.entries = [
      SeatedAlerts.allDayEntry(SeatedAlerts.event('bins', 'Bins out', 3, 0)),
    ];
    await pump(tester);
    expect(inRow('Bins out', find.text('9:00 AM')), findsOneWidget);

    await tester.tap(byId(SemanticsIds.alertsSettingsOpen));
    final pane = AlertSettingsRobot(tester);
    final sheet = AlertSheetRobot(tester);
    await pane.settle();
    await pane.tapRow(SemanticsIds.alertsDefaultAllDay);
    await sheet.pickTimeOfDay(const TimeOfDay(hour: 11, minute: 30));
    await sheet.save();
    await pane.settle();

    expect(byId(SemanticsIds.settingsPanel), findsOneWidget);
    expect(inRow('Bins out', find.text('11:30 AM')), findsOneWidget);
    expect(find.text('9:00 AM'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await pane.settle();
  });

  group('the column', () {
    void twoDays() {
      EventDigests.updateCache(const [SeatedAlerts.nextDays]);
      alerts.entries = [
        // 8:50 AM and 5:50 PM on one day, 10:50 PM on the next.
        SeatedAlerts.entry(SeatedAlerts.tea),
        SeatedAlerts.entry(SeatedAlerts.legDay),
        SeatedAlerts.entry(SeatedAlerts.event('late', 'Late swim', 3, 23)),
      ];
    }

    testWidgets('is 640 at the area\'s start, and the times one column: the '
        'titles of two days stand in one line', (tester) async {
      twoDays();
      await pump(tester);
      final list = tester.getRect(find.byType(MacAlertsList));
      final group = tester.getRect(inRow('Leg day', find.byType(FocusRing)));
      expect(group.left, list.left + ShellMetrics.pageColumnInset);
      expect(group.width, 606);
      expect(
        tester.getTopLeft(find.text(l10n.alertsMacNotice)).dx,
        list.left + 22 + ShellMetrics.alertNoticeGlyph + 8,
      );
      for (final heading in ['DIGESTS', 'Today', 'Tomorrow']) {
        expect(tester.getTopLeft(find.text(heading)).dx, list.left + 22);
      }

      final titles = {
        for (final title in ['Tea timer', 'Leg day', 'Late swim'])
          tester.getTopLeft(find.text(title)).dx,
      };
      expect(titles, hasLength(1));
      // As wide as the widest, which is the second day's.
      final widest = tester.getSize(find.text('10:50 PM')).width;
      expect(tester.getSize(find.text('8:50 AM')).width, widest);
      expect(
        titles.single,
        group.left + 16 + widest + 10 + RowMetrics.alertGlyphSlot + 10,
      );
      for (final title in ['Next days', 'Leg day']) {
        expect(
          tester.getSize(inRow(title, find.byType(InkWell)).first).height,
          RowMetrics.twoLineMinHeight,
        );
      }
    });

    for (final (language, zoom, size) in [
      ('en', 2.0, const Size(1280, 800)),
      ('de', 2.0, const Size(700, 480)),
      ('ro', 1.3, const Size(700, 480)),
    ]) {
      testWidgets('holds its rows in $language at $zoom, '
          '${size.width.toInt()} wide', (tester) async {
        signOut();
        twoDays();
        alerts.entries.add(SeatedAlerts.entry(SeatedAlerts.shift));
        final errors = await layoutErrorsDuring(() async {
          await pump(
            tester,
            surface: size,
            locale: Locale(language),
            zoom: zoom,
          );
          // The notice as the account says it.
          await tester.pump();
        });
        expect(errors, isEmpty);
        expect(byId(SemanticsIds.alertsNoticeSync), findsOneWidget);
        final list = tester.getRect(find.byType(MacAlertsList));
        expect(
          tester.getRect(byId(SemanticsIds.alertsNoticeSync)).right,
          lessThanOrEqualTo(list.right),
        );
      });
    }

    for (final (zoom, isBold, language, width) in const [
      (1.0, false, 'en', 1280),
      (1.3, false, 'en', 1280),
      (2.0, false, 'en', 1280),
      (1.0, true, 'en', 1280),
      (2.0, true, 'en', 1280),
      (1.0, false, 'de', 1280),
      (2.0, false, 'de', 700),
      (1.0, false, 'ro', 1280),
      (2.0, false, 'ro', 700),
      (1.0, false, 'en', 700),
      (2.0, false, 'en', 700),
    ]) {
      testWidgets('has the times as wide as the widest needs, $language at '
          '$zoom${isBold ? ' in bold' : ''}, $width wide', (tester) async {
        twoDays();
        await pump(
          tester,
          surface: Size(width.toDouble(), 800),
          locale: Locale(language),
          zoom: zoom,
          boldText: isBold,
        );

        final times = tester.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.textContaining(':50'),
            matching: find.byType(RichText),
          ),
        );
        expect(times, hasLength(3));
        final widest = [
          for (final time in times) time.getMaxIntrinsicWidth(double.infinity),
        ].reduce(math.max);
        for (final time in times) {
          expect(time.size.width, inInclusiveRange(widest, widest + 2));
        }
      });
    }
  });

  group('with', () {
    testWidgets('nothing at all it has the digests\' group and, under it, what '
        'to do', (tester) async {
      await pump(tester);

      expect(byId(SemanticsIds.alertsDigestAdd), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ColumnEmptyState),
          matching: find.text(l10n.alertsEmptyDesc),
        ),
        findsOneWidget,
      );
      expect(find.text(l10n.alertsMacNotice), findsOneWidget);
      expect(count(0), findsOneWidget);
    });

    testWidgets('digests alone it lists their sendings and is not empty', (
      tester,
    ) async {
      EventDigests.updateCache(const [SeatedAlerts.nextDays]);
      alerts.sendings = [
        SeatedAlerts.sending(SeatedAlerts.nextDays, SeatedAlerts.at(2, 21)),
      ];
      await pump(tester);

      expect(find.byType(ColumnEmptyState), findsNothing);
      final sending = byId(
        SemanticsIds.alertsDigestFire(
          SeatedAlerts.nextDays.id,
          SeatedAlerts.at(2, 21),
        ),
      );
      expect(sending, findsOneWidget);
      expect(
        find.descendant(of: sending, matching: find.byType(Switch)),
        findsNothing,
      );

      await tester.tap(sending);
      await tester.pumpAndSettle();
      expect(find.byType(DigestEditorSheet), findsOneWidget);
    });

    for (final (name, digest) in [
      ('a digest that is on and has nothing to send', SeatedAlerts.nextDays),
      ('digests that are all off', SeatedAlerts.birthdays),
    ]) {
      testWidgets('$name it is not empty either', (tester) async {
        EventDigests.updateCache([digest]);
        await pump(tester);

        expect(find.text(digest.name), findsOneWidget);
        expect(count(0), findsOneWidget);
        expect(find.byType(ColumnEmptyState), findsNothing);
      });
    }

    testWidgets('ten digests it offers no more', (tester) async {
      EventDigests.updateCache([
        for (var index = 0; index < 10; index++)
          EventDigest(id: 'd$index', name: 'Digest $index'),
      ]);
      await pump(tester);

      expect(find.text('Digest 9'), findsOneWidget);
      expect(byId(SemanticsIds.alertsDigestAdd), findsNothing);
    });
  });

  void showFocus() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
  }

  testWidgets('Tab goes from the gear to the notice\'s button and on to the '
      'rows, and Enter opens an alert\'s', (tester) async {
    showFocus();
    signOut();
    alerts.entries = [SeatedAlerts.entry(SeatedAlerts.legDay)];
    await pump(tester);
    await tester.pump();

    bool hasKeys(Finder control) => find
        .descendant(
          of: control,
          matching: find.byElementPredicate(
            (element) => element == FocusManager.instance.primaryFocus?.context,
          ),
        )
        .evaluate()
        .isNotEmpty;
    Future<void> tab() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }

    final gear = find.ancestor(
      of: find.byIcon(Icons.settings_rounded),
      matching: find.byType(IconButton),
    );
    for (var stops = 0; !hasKeys(gear) && stops < 40; stops++) {
      await tab();
    }
    expect(hasKeys(gear), isTrue);
    for (final next in [
      find.widgetWithText(TextButton, l10n.sharingSettings),
      row(l10n.digestsAdd),
      row('Leg day'),
    ]) {
      await tab();
      expect(hasKeys(next), isTrue, reason: '$next');
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    final page = alerts.shell.controller
        .stackOf(alerts.shell.controller.landed!)
        .last
        .page;
    expect((page as CalendarPage).initialEventId, 'leg');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('by the keys each row is a stop and its switch the next, with '
      'the ring on the row alone', (tester) async {
    showFocus();
    EventDigests.updateCache(const [SeatedAlerts.nextDays]);
    alerts.entries = [SeatedAlerts.entry(SeatedAlerts.legDay)];
    await pump(tester);

    bool isRinged(Finder inside) {
      final ring = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find
                  .ancestor(of: inside, matching: find.byType(FocusRing))
                  .first,
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      return (ring.decoration as BoxDecoration).border != null;
    }

    final add = find.text(l10n.digestsAdd);
    final digest = find.text('Next days');
    final alert = find.text('Leg day');
    Future<void> tab() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }

    for (var stops = 0; !isRinged(digest) && stops < 40; stops++) {
      await tab();
    }
    expect(isRinged(digest), isTrue);
    await tab();
    expect(isRinged(digest), isFalse, reason: 'its switch has the keys');
    await tab();
    expect(isRinged(add), isTrue);
    await tab();
    expect(isRinged(alert), isTrue);
    await tab();
    expect(isRinged(alert), isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(switchOf(tester, 'Leg day').value, isFalse);

    for (var back = 0; back < 2; back++) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
    }
    expect(isRinged(add), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(DigestEditorSheet), findsOneWidget);
  });

  group('an alarm whose event goes with it', () {
    Finder button() => byId(SemanticsIds.alertsCancel('tea'));
    Finder entry() => byId(SemanticsIds.rowActionCancelAlarm);
    Finder question() =>
        find.text(l10n.alertsCancelAlarmConfirm(SeatedAlerts.tea.title));
    Iterable<DeleteCalendarEvent> deletes() =>
        dispatched.events.whereType<DeleteCalendarEvent>();

    Future<void> rightClick(WidgetTester tester, String title) async {
      await tester.tap(find.text(title), buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
    }

    setUp(() {
      EventDigests.updateCache(const [SeatedAlerts.nextDays]);
      alerts.entries = [
        SeatedAlerts.entry(SeatedAlerts.tea),
        SeatedAlerts.entry(SeatedAlerts.legDay),
        SeatedAlerts.entry(SeatedAlerts.shift.copyWith(removeAfterAlert: true)),
      ];
    });

    testWidgets('has a button before its switch, no other row has one, and '
        'its row is as high as theirs', (tester) async {
      await pump(tester);

      expect(find.byIcon(Icons.alarm_off_rounded), findsOneWidget);
      final glyph = tester.widget<IconButton>(
        find.descendant(of: button(), matching: find.byType(IconButton)),
      );
      expect(glyph.iconSize, 18);
      expect(glyph.color, colorsOf(tester).onSurfaceVariant);
      expect(glyph.tooltip, 'Cancel alarm');
      final square = tester.getRect(
        find.descendant(of: button(), matching: find.byType(IconButton)),
      );
      expect(square.size, const Size.square(28));
      // The switch's box has 3 of air before its track.
      final toggle = tester.getRect(inRow('Tea timer', find.byType(Switch)));
      expect(toggle.left + 3 - square.right, moreOrLessEquals(6));
      expect(
        tester
            .getSize(inRow('Tea timer', find.byType(MouseRegion)).first)
            .height,
        tester.getSize(inRow('Leg day', find.byType(MouseRegion)).first).height,
      );
    });

    testWidgets('has a menu of that one thing under a right-click, its text '
        'and its switch alike; no other row has one', (tester) async {
      await pump(tester);
      for (final title in ['Leg day', 'Night shift', 'Next days']) {
        await rightClick(tester, title);
        expect(entry(), findsNothing);
      }

      await tester.tap(
        inRow('Tea timer', find.byType(Switch)),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(entry(), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(entry(), findsNothing);

      await rightClick(tester, 'Tea timer');
      expect(
        inkOf(
          tester,
          find.descendant(of: entry(), matching: find.byType(Text)),
        ),
        colorsOf(tester).error,
      );
      await tester.tap(entry());
      await tester.pumpAndSettle();
      expect(question(), findsOneWidget);
      expect(deletes(), isEmpty);
    });

    testWidgets('is not asked about once its row left under the open menu', (
      tester,
    ) async {
      // Another of its kind stays.
      alerts.entries.add(
        SeatedAlerts.entry(
          SeatedAlerts.event(
            'eggs',
            'Egg timer',
            2,
            20,
          ).copyWith(removeAfterAlert: true),
        ),
      );
      await pump(tester);
      await rightClick(tester, 'Tea timer');
      await tester.pump(const Duration(hours: 1));
      await tester.pump();
      expect(find.text('Tea timer'), findsNothing);
      expect(byId(SemanticsIds.alertsCancel('eggs')), findsOneWidget);

      await tester.tap(entry());
      await tester.pumpAndSettle();
      expect(question(), findsNothing);
    });

    testWidgets('is cancelled by the keys alone: the row, its button, its '
        'switch; the question is put with Cancel in front', (tester) async {
      showFocus();
      await pump(tester);
      bool hasKeys(Finder control) {
        final focused = FocusManager.instance.primaryFocus?.context;
        return find
            .descendant(
              of: control,
              matching: find.byElementPredicate((e) => e == focused),
            )
            .evaluate()
            .isNotEmpty;
      }

      bool isRinged() {
        final ring = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: inRow('Tea timer', find.byType(FocusRing)),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        return (ring.decoration as BoxDecoration).border != null;
      }

      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      for (var stops = 0; !isRinged() && stops < 40; stops++) {
        await press(LogicalKeyboardKey.tab);
      }
      expect(isRinged(), isTrue);
      await press(LogicalKeyboardKey.tab);
      expect(hasKeys(button()), isTrue);
      expect(isRinged(), isFalse, reason: 'the button has its own line');
      await press(LogicalKeyboardKey.tab);
      expect(hasKeys(inRow('Tea timer', find.byType(Switch))), isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await press(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      await press(LogicalKeyboardKey.enter);
      expect(question(), findsOneWidget);
      expect(hasKeys(find.widgetWithText(TextButton, l10n.cancel)), isTrue);
      await press(LogicalKeyboardKey.enter);
      expect(question(), findsNothing);
      expect(hasKeys(button()), isTrue);
      expect(deletes(), isEmpty);

      await press(LogicalKeyboardKey.enter);
      await press(LogicalKeyboardKey.tab);
      await press(LogicalKeyboardKey.enter);
      expect(deletes().single.eventId, 'tea');
    });

    testWidgets('has its button read after the row and before the switch, a '
        'node of its own', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);

      final row = tester.getSemantics(
        find.bySemanticsLabel(RegExp(r'^8:50 AM\nTea timer\n')),
      );
      final cancel = tester.getSemantics(button());
      final toggle = tester.getSemantics(
        find.bySemanticsLabel(l10n.alertsToggleLabel('Tea timer')),
      );
      final data = cancel.getSemanticsData();
      expect(data.tooltip, l10n.alertsCancelAlarm);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(cancel.parent, row.parent);
      final read = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.id)
          .toList();
      expect(read.indexOf(cancel.id), read.indexOf(row.id) + 1);
      expect(read.indexOf(toggle.id), read.indexOf(cancel.id) + 1);
      semantics.dispose();
    });
  });

  testWidgets('a screen reader hears a row as one button with all it says, '
      'its switch after it, and the days as headings', (tester) async {
    final semantics = tester.ensureSemantics();
    EventDigests.updateCache(const [SeatedAlerts.nextDays]);
    alerts.entries = [
      SeatedAlerts.entry(SeatedAlerts.legDay),
      SeatedAlerts.entry(
        SeatedAlerts.shift,
        alert: SeatedAlerts.alert(SeatedAlerts.shift, mode: AlertMode.notify),
      ),
    ];
    await pump(tester);

    SemanticsNode nodeOf(Pattern label) =>
        tester.getSemantics(find.bySemanticsLabel(label));
    final row = nodeOf('5:50 PM\nLeg day\nAlarm\n10 min before');
    expect(row.getSemanticsData().flagsCollection.isButton, isTrue);
    expect(row.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    expect(
      find.bySemanticsLabel(
        '7:50 PM\nFrom Maria, Night shift\nReminder\n10 min before',
      ),
      findsOneWidget,
    );
    final toggle = nodeOf('Alert for Leg day');
    expect(toggle.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    // No button in a button: the switch is beside the row's, and read next.
    expect(toggle.parent, row.parent);
    final read = tester.semantics
        .simulatedAccessibilityTraversal()
        .map((node) => node.id)
        .toList();
    expect(read.indexOf(toggle.id), read.indexOf(row.id) + 1);
    expect(
      tester
          .getSemantics(
            byId(SemanticsIds.alertsDigestSwitch(SeatedAlerts.nextDays.id)),
          )
          .getSemanticsData()
          .label,
      'Next days',
    );
    for (final heading in [l10n.alertsDigestChannel, 'Today', 'Tomorrow']) {
      expect(nodeOf(heading).getSemanticsData().headingLevel, 2);
    }
    semantics.dispose();
  });
}
