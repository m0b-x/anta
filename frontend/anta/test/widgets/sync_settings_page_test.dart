import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:anta/bloc/pairing/pairing_bloc.dart';
import 'package:anta/bloc/share/share_bloc.dart';
import 'package:anta/bloc/sync/sync_bloc.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/cloud_data_region.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/sync_limits.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/pair_record.dart';
import 'package:anta/models/share_overview.dart';
import 'package:anta/models/sync_binding.dart';
import 'package:anta/pages/sharing_page.dart';
import 'package:anta/pages/sync_settings_page.dart';
import 'package:anta/models/app_user.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/pairing_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/sync/sync_cadence.dart';
import 'package:anta/services/sync/sync_gateway.dart' show SyncSpaceRef;
import 'package:anta/utils/auth_error.dart';
import 'package:anta/utils/data_notice.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/settings_section_list.dart';
import 'package:anta/widgets/settings_search_field.dart';
import 'package:anta/widgets/share_events_sheets.dart';
import 'package:anta/widgets/sync_activity_bar.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../services/pairing_support.dart';
import '../support/fake_share_service.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';

/// An account whose sign-in fails offline, the way to the failure row and
/// its Retry button.
class _OfflineAuthService extends FakeAuthService {
  @override
  Future<AppUser?> signInWithGoogle() async =>
      throw const AuthException(AuthError.offline);
}

/// Keeps every event the page sends, so a cancelled dialog can be shown to
/// have sent none.
class _RecordingSyncBloc extends SyncBloc {
  _RecordingSyncBloc({required super.authService});

  final List<SyncEvent> events = [];

  /// Puts the page in a state the account fakes cannot reach — a database
  /// bound to a space, whose stop row asks before it stops.
  void show(SyncState state) => emit(state);

  @override
  void onEvent(SyncEvent event) {
    events.add(event);
    super.onEvent(event);
  }
}

/// Counts who listens to its states, so a wait that ended can be shown to
/// have left no subscription behind.
class _ListenedShareBloc extends ShareBloc {
  _ListenedShareBloc({super.service, super.calendarChanges});

  int listeners = 0;

  @override
  Stream<ShareState> get stream {
    final source = super.stream;
    late StreamSubscription<ShareState> forwarding;
    late final StreamController<ShareState> out;
    out = StreamController<ShareState>(
      sync: true,
      onListen: () {
        listeners++;
        forwarding = source.listen(
          out.add,
          onError: out.addError,
          onDone: out.close,
        );
      },
      onCancel: () {
        listeners--;
        return forwarding.cancel();
      },
    );
    return out.stream;
  }
}

class _RecordingPairingBloc extends PairingBloc {
  _RecordingPairingBloc({required super.authService, required super.gateway});

  final List<PairingEvent> events = [];

  @override
  void onEvent(PairingEvent event) {
    events.add(event);
    super.onEvent(event);
  }

  /// Puts the page in a state the fakes pass through too fast to catch — a
  /// request in flight.
  void show(PairingState state) => emit(state);
}

/// The Sharing page's smoke suite (D14 of `docs/settings-rework-roadmap.md`):
/// it opens signed out and signed in, measures at de 2.0 on the small phone,
/// and its confirmations — sign out, paired or not, and unpair — cancel with
/// no event to either bloc and no write to the account or the gateway. Since
/// S6 each action is its row's tap, the action's word the row's value.
///
/// The page builds its own blocs through `getIt`, so the suite registers
/// factories that hand out recording blocs over the pairing fakes, and binds
/// `PairingService` to an in-memory database before the page asks for it.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late FakeAuthService auth;
  late FakePairingGateway gateway;
  late SettingsService settings;
  _RecordingSyncBloc? syncBloc;
  _RecordingPairingBloc? pairingBloc;
  late FakeShareService share;
  var shareBlocs = 0;

  /// The share bloc the page built first — its own.
  _ListenedShareBloc? pageShare;

  /// While set, every share read waits on it: the page's first load has
  /// not landed until a case completes it.
  Completer<void>? shareGate;

  /// Whether sharing cannot be opened: every load ends failed.
  var shareFails = false;

  final l10n = AppLocalizationsEn();

  /// Binds the account, the pairing singleton and the two bloc factories;
  /// [paired] plants an active pair with Ana, which the first load adopts;
  /// [available] false is a build without sync, the QA build's state.
  ///
  /// The share bloc's factory counts what it builds: a page that never
  /// paired must build none. Paired, sharing reads as ready with Ana and
  /// [overview] as what this database shares.
  Future<void> boot({
    AppUser? user,
    bool paired = false,
    bool offline = false,
    bool available = true,
    ShareOverview overview = ShareOverview.empty,
  }) async {
    share = FakeShareService(
      availability: paired
          ? ShareReady(
              ShareAudience(
                id: 'pair-1',
                displayName: userB.displayName,
                members: const [],
              ),
            )
          : const ShareNotPaired(),
    )..shareOverview = overview;
    shareBlocs = 0;
    pageShare = null;
    shareGate = null;
    shareFails = false;
    GetIt.I.registerFactory<ShareBloc>(() {
      shareBlocs++;
      final bloc = _ListenedShareBloc(
        service: () async {
          await shareGate?.future;
          if (shareFails) throw StateError('sharing not opened');
          return share;
        },
        calendarChanges: const Stream.empty(),
      );
      pageShare ??= bloc;
      return bloc;
    });
    auth = offline
        ? _OfflineAuthService()
        : FakeAuthService(available: available, user: user);
    gateway = FakePairingGateway();
    if (paired) {
      gateway.seedPair(
        [userA.uid, userB.uid],
        {userB.uid: PairProfile.fromUser(userB)},
      );
    }
    settings = SettingsService.forTesting(db);
    await PairingService.forTesting(
      auth: auth,
      gateway: gateway,
      settings: settings,
    );
    GetIt.I.registerFactory<SyncBloc>(
      () => syncBloc = _RecordingSyncBloc(authService: auth),
    );
    GetIt.I.registerFactory<PairingBloc>(
      () => pairingBloc = _RecordingPairingBloc(
        authService: auth,
        gateway: gateway,
      ),
    );
  }

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    PairingService.reset();
    syncBloc = null;
    pairingBloc = null;
    db = await openTestDatabase();
  });

  tearDown(() async {
    await GetIt.I.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    PairingService.reset();
    await gateway.dispose();
    await db.close();
  });

  /// Drift answers on futures `FakeAsync` alone never completes, so real time
  /// and pumped frames are interleaved rather than `pumpAndSettle` used.
  Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(412, 915),
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    ThemeData? theme,
    bool openSharing = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        // The page asks it whether another page stands over it.
        navigatorObservers: [AppNavigator.routeObserver],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: SyncSettingsPage(openSharing: openSharing),
      ),
    );
    await settle(tester);
  }

  /// Every line the page's rows draw, as [summaryOf] reads one.
  List<String> rowLines(WidgetTester tester) => [
    for (final line in tester.widgetList<HighlightedText>(
      find.byType(HighlightedText),
    ))
      line.text,
  ];

  /// The paired row's description as drawn: its slot lays the summary's
  /// templates out unseen beside it, so the words are read off the row's
  /// own text, the last after its title.
  String summaryOf(WidgetTester tester) => tester
      .widgetList<HighlightedText>(
        find.descendant(
          of: find.bySemanticsIdentifier(SemanticsIds.sharingPaired),
          matching: find.byType(HighlightedText),
        ),
      )
      .last
      .text;

  /// The ended notice's title; the paired row draws the same words.
  Finder notice() => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.text(l10n.pairingEndedTitle),
  );

  Future<void> answerDialog(WidgetTester tester, String id) async {
    await tester.tap(find.bySemanticsIdentifier(id));
    await settle(tester);
  }

  testWidgets('signed out, it opens with the sign-in row and the pairing row '
      'disabled', (tester) async {
    await boot();
    await pumpPage(tester);

    expect(syncBloc!.state, const SyncSignedOut());
    expect(pairingBloc!.state, const PairingSignedOut());
    expect(find.text(l10n.signInWithGoogle), findsOneWidget);
    expect(find.text(l10n.pairingSignInFirst), findsOneWidget);
    expect(find.text(l10n.signOut), findsNothing);
    expect(find.bySemanticsIdentifier(SemanticsIds.sharingSignIn), findsOne);
    expect(find.bySemanticsIdentifier(SemanticsIds.sharingList), findsOne);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('without sync, it opens on the disabled unavailable row, '
      'identified, and no pairing section', (tester) async {
    await boot(available: false);
    await pumpPage(tester);

    expect(syncBloc!.state, const SyncUnavailable());
    expect(find.text(l10n.syncUnavailablePlatform), findsOneWidget);
    expect(
      tester
          .widget<ListTile>(
            find.ancestor(
              of: find.text(l10n.syncUnavailablePlatform),
              matching: find.byType(ListTile),
            ),
          )
          .enabled,
      isFalse,
    );
    expect(
      find.bySemanticsIdentifier(SemanticsIds.sharingUnavailable),
      findsOne,
    );
    expect(
      find.bySemanticsIdentifier(SemanticsIds.sharingSignIn),
      findsNothing,
    );
    expect(pairingBloc!.state, const PairingUnavailable());
    expect(find.bySemanticsIdentifier(SemanticsIds.sharingPair), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('signed in and paired, it opens with the account reading its '
      'action and the partner\'s row saying what is shared, a chevron in '
      'place of Unpair', (tester) async {
    await boot(user: userA, paired: true);
    await pumpPage(tester);

    expect(syncBloc!.state, isA<SyncSignedIn>());
    expect(pairingBloc!.state, isA<PairingPaired>());
    expect(find.text(userA.displayName!), findsOneWidget);
    expect(find.text(l10n.pairingPairedWith(userB.displayName!)), findsOne);
    expect(find.byType(TextButton), findsNothing);
    expect(
      find.descendant(
        of: find.bySemanticsIdentifier(SemanticsIds.sharingSignOut),
        matching: find.text(l10n.signOut),
      ),
      findsOneWidget,
    );
    expect(summaryOf(tester), l10n.shareNothingYet);
    expect(
      find.descendant(
        of: find.bySemanticsIdentifier(SemanticsIds.sharingPaired),
        matching: find.byIcon(Icons.chevron_right_rounded),
      ),
      findsOneWidget,
    );
    expect(find.text(l10n.unpair), findsNothing);
    expect(
      find.bySemanticsIdentifier(SemanticsIds.sharingUnpair),
      findsNothing,
    );
    // The page's load, never the Sharing page's shared read.
    expect(share.sharedReads, 0);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('never paired, no share bloc is built and the pairing row is '
      'today\'s', (tester) async {
    await boot(user: userA);
    await pumpPage(tester);

    expect(pairingBloc!.state, isA<PairingUnpaired>());
    expect(shareBlocs, 0);
    expect(share.overviews, 0);
    expect(find.text(l10n.pairingNotPairedDesc), findsOneWidget);
    expect(find.bySemanticsIdentifier(SemanticsIds.sharingPair), findsOne);
    expect(
      find.bySemanticsIdentifier(SemanticsIds.sharingPaired),
      findsNothing,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the paired row sums up what is shared from plural parts, at '
      'one height with and without, and opens the Sharing page', (
    tester,
  ) async {
    CalendarEvent event(String id) => CalendarEvent(
      id: id,
      title: id,
      categoryId: 'other',
      startDate: DateTime(2026, 11, 12),
    );
    const category = CalendarCategory(
      id: 'work',
      name: 'Work',
      colorValue: 0xFF1E88E5,
      iconKey: 'event',
      sortOrder: 0,
      isBuiltIn: false,
    );
    await boot(
      user: userA,
      paired: true,
      overview: ShareOverview(
        categories: const [category, category, category],
        events: [
          MySharedEvent(event: event('a'), categoryShared: false),
          MySharedEvent(event: event('b'), categoryShared: false),
        ],
      ),
    );
    await pumpPage(tester);
    final paired = find.bySemanticsIdentifier(SemanticsIds.sharingPaired);

    expect(
      summaryOf(tester),
      '${l10n.shareSummaryCategories(3)}, ${l10n.shareSummaryEvents(2)}',
    );
    final withSummary = tester.getRect(paired);

    share.shareOverview = ShareOverview(
      events: [MySharedEvent(event: event('a'), categoryShared: false)],
    );
    share.emit(share.availability);
    await settle(tester, rounds: 4);
    expect(summaryOf(tester), l10n.shareSummaryEvents(1));
    // A summary reads the folders' count alone, never their names.
    share.shareOverview = const ShareOverview(
      categories: [category, category, category],
      folderCount: 1,
    );
    share.emit(share.availability);
    await settle(tester, rounds: 4);
    expect(summaryOf(tester), '3 categories, 1 folder');
    expect(tester.getRect(paired), withSummary);
    share.shareOverview = ShareOverview.empty;
    share.emit(share.availability);
    await settle(tester, rounds: 4);
    expect(summaryOf(tester), l10n.shareNothingYet);
    expect(tester.getRect(paired), withSummary);

    share.shareOverview = ShareOverview(
      events: [MySharedEvent(event: event('a'), categoryShared: false)],
    );
    await tester.tap(paired);
    await settle(tester);
    expect(find.byType(SharingPage), findsOneWidget);
    expect(share.sharedReads, 1);

    // Its Single events entry opens the sheet of the events shared one by
    // one, whose rows are read rows: only their ✕ acts.
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.sharingMineEvents),
    );
    await settle(tester);
    final sheet = find.byType(MySharedEventsSheet);
    expect(sheet, findsOneWidget);
    final row = tester.widget<FormPickerRow>(
      find.descendant(of: sheet, matching: find.byType(FormPickerRow)),
    );
    expect(row.label, 'a');
    expect(row.onTap, isNull);
    expect(
      find.bySemanticsIdentifier(SemanticsIds.shareEventUnshare('a')),
      findsOneWidget,
    );

    Navigator.of(tester.element(sheet)).pop();
    await settle(tester);
    expect(sheet, findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a pair ended by a partner with no name to say: the notice '
      'and the row\'s line both say "your partner" — never a sentence that '
      'starts with a blank (device leg 2, R5)', (tester) async {
    await boot(user: userA);
    await pumpPage(tester);

    pairingBloc!.show(PairingEnded.from('  '));
    await settle(tester);

    expect(notice(), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10n.pairingEndedByPartner),
      ),
      findsOneWidget,
    );
    // The row behind the notice, while the pair still reads as ended.
    expect(rowLines(tester), contains(l10n.pairingEndedByPartner));
    expect(rowLines(tester), isNot(contains(l10n.pairingEndedBy('  '))));

    await answerDialog(tester, SemanticsIds.sharingEndedNoticeClose);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(seconds: 250)));

  testWidgets(
    'a pair ended by a partner with a name says it in both',
    (tester) async {
      await boot(user: userA);
      await pumpPage(tester);

      pairingBloc!.show(PairingEnded.from('Ana'));
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(l10n.pairingEndedBy('Ana')),
        ),
        findsOneWidget,
      );
      // The row behind the notice, while the pair still reads as ended.
      expect(rowLines(tester), contains(l10n.pairingEndedBy('Ana')));
      await answerDialog(tester, SemanticsIds.sharingEndedNoticeClose);

      await tester.pumpWidget(const SizedBox.shrink());
    },
    timeout: const Timeout(Duration(seconds: 250)),
  );

  // The order the Sharing page's leave relies on: this page raises its
  // ended notice before the Sharing page hears the pair end, so the page
  // takes itself and the sheet over it out from under the notice.
  testWidgets('a pair that ends under the Sharing page and its sheet leaves '
      'the ended notice alone on this page', (tester) async {
    await boot(
      user: userA,
      paired: true,
      overview: ShareOverview(
        events: [
          MySharedEvent(
            event: CalendarEvent(
              id: 'a',
              title: 'a',
              categoryId: 'other',
              startDate: DateTime(2026, 11, 12),
            ),
            categoryShared: false,
          ),
        ],
      ),
    );
    await pumpPage(tester);
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sharingPaired));
    await settle(tester);
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.sharingMineEvents),
    );
    await settle(tester);
    expect(find.byType(MySharedEventsSheet), findsOneWidget);

    pairingBloc!.show(PairingEnded(partnerName: userB.displayName));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(notice(), findsOneWidget);
    expect(find.byType(MySharedEventsSheet), findsNothing);
    expect(find.byType(SharingPage), findsNothing);
    expect(find.byType(SyncSettingsPage), findsOneWidget);

    await answerDialog(tester, SemanticsIds.sharingEndedNoticeClose);
    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SyncSettingsPage), findsOneWidget);
    expect(pairingBloc!.events, contains(const EndedNoticeDismissed()));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a failed sign-in reads Retry on the account row, and its tap '
      'asks again', (tester) async {
    await boot(offline: true);
    await pumpPage(tester);
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sharingSignIn));
    await settle(tester);
    expect(syncBloc!.state, const SyncFailure(AuthError.offline));
    final before = syncBloc!.events.length;

    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sharingRetry));
    await settle(tester);

    expect(syncBloc!.events.sublist(before), [const SignInRequested()]);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('a partner\'s single event tapped on the Sharing page (D33)', () {
    final run = CalendarEvent(
      id: 'e-run',
      title: 'Morning run',
      categoryId: 'general',
      startDate: DateTime.utc(2026, 11, 20),
      fromPartner: true,
    );
    late List<({DateTime day, String? eventId})> opened;

    setUp(() {
      opened = [];
      SyncSettingsPage.openOccurrence = ({required day, required eventId}) {
        opened.add((day: day, eventId: eventId));
        return Future<void>.value();
      };
    });

    tearDown(
      () => SyncSettingsPage.openOccurrence =
          AppNavigator.toCalendarOccurrenceFromList,
    );

    Future<void> openList(WidgetTester tester) async {
      await boot(
        user: userA,
        paired: true,
        overview: ShareOverview(partnerEvents: [run]),
      );
      share.partnerRows.add('calendar_events/e-run');
      await pumpPage(tester, openSharing: true);
      await settle(tester, rounds: 4);
      final entry = find.bySemanticsIdentifier(
        SemanticsIds.sharingTheirsEvents,
      );
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await settle(tester, rounds: 4);
      expect(find.text('Morning run'), findsOneWidget);
    }

    testWidgets('opens it through the calendar\'s door for an event opened '
        'from outside it, on its day', (tester) async {
      await openList(tester);

      await tester.tap(find.text('Morning run'));
      await settle(tester, rounds: 4);

      expect(opened, hasLength(1));
      expect(opened.single.eventId, 'e-run');
      expect(opened.single.day.isUtc, isTrue);
      expect(find.byType(SharingPage), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('gone by the time of the tap, nothing opens', (tester) async {
      await openList(tester);
      share.partnerRows.clear();

      await tester.tap(find.text('Morning run'));
      await settle(tester, rounds: 4);

      expect(opened, isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  // A share notice's View (share surfaces §6.14): the Sharing page on top,
  // once, so back lands on Sync & sharing.
  group('opened to show what is shared', () {
    testWidgets('paired, it opens the Sharing page once, and not again '
        'after coming back from it', (tester) async {
      await boot(user: userA, paired: true);
      await pumpPage(tester, openSharing: true);

      expect(find.byType(SharingPage), findsOneWidget);
      expect(find.byType(SyncSettingsPage, skipOffstage: false), findsOne);

      Navigator.of(tester.element(find.byType(SharingPage))).pop();
      await settle(tester);
      expect(find.byType(SharingPage), findsNothing);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.sharingPaired),
        findsOneWidget,
      );

      // A later paired state — a reload, a busy flag cleared — is not a
      // second ask.
      final paired = pairingBloc!.state as PairingPaired;
      pairingBloc!.show(PairingPaired(partner: paired.partner, busy: true));
      await settle(tester, rounds: 3);
      pairingBloc!.show(PairingPaired(partner: paired.partner));
      await settle(tester);
      expect(find.byType(SharingPage), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('not paired, it never opens the Sharing page and builds no '
        'share bloc', (tester) async {
      await boot(user: userA);
      await pumpPage(tester, openSharing: true);

      expect(pairingBloc!.state, isA<PairingUnpaired>());
      expect(find.byType(SharingPage), findsNothing);
      expect(shareBlocs, 0);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('asked while it is up, paired, it opens the Sharing page '
        'once', (tester) async {
      addTearDown(() => AppNavigator.sharingRequested.value = false);
      await boot(user: userA, paired: true);
      await pumpPage(tester);
      expect(find.byType(SharingPage), findsNothing);

      AppNavigator.sharingRequested.value = true;
      await settle(tester);
      expect(find.byType(SharingPage), findsOneWidget);
      expect(AppNavigator.sharingRequested.value, isFalse);

      Navigator.of(tester.element(find.byType(SharingPage))).pop();
      await settle(tester);
      final paired = pairingBloc!.state as PairingPaired;
      pairingBloc!.show(PairingPaired(partner: paired.partner));
      await settle(tester);
      expect(find.byType(SharingPage), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('asked while it is up, not paired, it opens nothing and '
        'builds no share bloc', (tester) async {
      addTearDown(() => AppNavigator.sharingRequested.value = false);
      await boot(user: userA);
      await pumpPage(tester);

      AppNavigator.sharingRequested.value = true;
      await settle(tester);
      expect(find.byType(SharingPage), findsNothing);
      expect(AppNavigator.sharingRequested.value, isFalse);
      expect(shareBlocs, 0);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('paired, without the ask it stays on Sync & sharing', (
      tester,
    ) async {
      await boot(user: userA, paired: true);
      await pumpPage(tester);

      expect(pairingBloc!.state, isA<PairingPaired>());
      expect(find.byType(SharingPage), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('the paired row\'s height', () {
    // Measured with Roboto, as a phone lays the words out.
    setUpAll(loadGoldenFonts);

    for (final (scale, locale) in [
      (1.0, const Locale('en')),
      (1.3, const Locale('en')),
      (2.0, const Locale('de')),
    ]) {
      testWidgets('at $scale in ${locale.languageCode} the paired row is one '
          'height with a summary and with nothing shared', (tester) async {
        await boot(
          user: userA,
          paired: true,
          overview: ShareOverview(
            events: [
              MySharedEvent(
                event: CalendarEvent(
                  id: 'a',
                  title: 'a',
                  categoryId: 'other',
                  startDate: DateTime(2026, 11, 12),
                ),
                categoryShared: false,
              ),
            ],
          ),
        );
        final errors = await layoutErrorsDuring(
          () => pumpPage(
            tester,
            size: const Size(360, 2400),
            locale: locale,
            textScale: scale,
          ),
        );
        expect(errors.map((e) => e.exceptionAsString()), isEmpty);
        final paired = find.bySemanticsIdentifier(SemanticsIds.sharingPaired);
        final withSummary = tester.getSize(paired).height;
        share.shareOverview = ShareOverview.empty;
        share.emit(share.availability);
        await settle(tester, rounds: 4);

        expect(tester.getSize(paired).height, withSummary);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  testWidgets('while an unpair runs the row stays, disabled in place, and '
      'its tap opens nothing', (tester) async {
    await boot(user: userA, paired: true);
    await pumpPage(tester);
    final paired = pairingBloc!.state as PairingPaired;
    pairingBloc!.show(PairingPaired(partner: paired.partner, busy: true));
    await settle(tester);

    final row = find.descendant(
      of: find.bySemanticsIdentifier(SemanticsIds.sharingPaired),
      matching: find.byType(ListTile),
    );
    expect(tester.widget<ListTile>(row).enabled, isFalse);
    expect(
      find.descendant(
        of: row,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    final events = [...pairingBloc!.events];

    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sharingPaired));
    await settle(tester);

    expect(find.byType(SharingPage), findsNothing);
    expect(pairingBloc!.events, events);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('a confirmation says my alerts on what the partner shares turn off '
      '(D30, A14)', () {
    const bound = SyncStatus(
      binding: SyncBinding(
        spaceId: 'space-1',
        ownerUid: 'uid-a',
        accountUid: 'uid-a',
      ),
    );
    final holding = ShareOverview(
      partnerCategories: [
        PartnerSharedCategory(
          category: const CalendarCategory(
            id: 'p-night',
            name: 'Night shift',
            colorValue: 0xFF3949AB,
            iconKey: 'event',
            sortOrder: 0,
            isBuiltIn: false,
            fromPartner: true,
          ),
          joinsMine: false,
          shown: true,
          eventCount: 3,
        ),
      ],
    );
    final alerts = l10n.shareAlertsTurnOffLine(userB.displayName!);
    final received = l10n.syncStopReceivedLine(userB.displayName!);

    // Each dialog: the row that asks, its confirm button, its body, and the
    // sentences a paired database holding the partner's rows adds before
    // the alerts' line.
    final dialogs = [
      (
        what: 'Stop syncing',
        row: SemanticsIds.sharingSyncStop,
        confirm: SemanticsIds.sharingSyncStopConfirm,
        body: l10n.syncStopConfirmBody,
        held: ' $received',
      ),
      (
        what: 'Delete cloud copy',
        row: SemanticsIds.sharingSyncDelete,
        confirm: SemanticsIds.sharingSyncDeleteConfirm,
        body: l10n.syncDeleteCloudConfirmBody,
        held: '',
      ),
      (
        what: 'Delete account',
        row: SemanticsIds.sharingDeleteAccount,
        confirm: SemanticsIds.sharingDeleteAccountConfirm,
        body: l10n.syncDeleteAccountConfirmBody,
        held: '',
      ),
    ];

    Future<void> tapRow(
      WidgetTester tester,
      String id, {
      PairingState? before,
    }) async {
      await pumpPage(tester);
      syncBloc!.show(const SyncSignedIn(userA, status: bound));
      await settle(tester, rounds: 4);
      if (before != null) {
        pairingBloc!.show(before);
        await settle(tester, rounds: 2);
      }
      final row = find.bySemanticsIdentifier(id);
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
    }

    // A tap before the pairing has answered: not paired is not yet known.
    for (final dialog in dialogs) {
      testWidgets('${dialog.what}: asked before the pairing has loaded, it '
          'waits for it within the bound and says the sentence', (
        tester,
      ) async {
        await boot(user: userA, paired: true, overview: holding);
        share.armedByCategory = {'p-night': 2};
        await tapRow(tester, dialog.row, before: const PairingLoading());
        await tester.pump();
        expect(find.bySemanticsIdentifier(dialog.confirm), findsNothing);

        pairingBloc!.show(PairingPaired(partner: PairProfile.fromUser(userB)));
        await settle(tester, rounds: 4);

        expect(
          find.text('${dialog.body}${dialog.held} $alerts'),
          findsOneWidget,
        );
        await answerDialog(tester, SemanticsIds.sheetCancel);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('the Mac\'s words: what is received leaves this Mac, and a '
        'sync by hand is a click', (tester) async {
      await boot(user: userA, paired: true, overview: holding);
      await tapRow(tester, SemanticsIds.sharingSyncStop);
      await settle(tester, rounds: 4);
      expect(
        find.text(
          '${l10n.syncStopConfirmBody} '
          '${l10n.syncStopReceivedLineMac(userB.displayName!)}',
        ),
        findsOneWidget,
      );
      await answerDialog(tester, SemanticsIds.sheetCancel);

      syncBloc!.show(
        const SyncSignedIn(
          userA,
          status: SyncStatus(
            binding: SyncBinding(
              spaceId: 'space-1',
              ownerUid: 'uid-a',
              accountUid: 'uid-a',
            ),
            cadence: SyncCadence.manual,
          ),
        ),
      );
      await settle(tester, rounds: 4);
      expect(rowLines(tester), contains(l10n.syncAutomaticOffDescMac));
      expect(rowLines(tester), isNot(contains(l10n.syncAutomaticOffDesc)));

      await tester.pumpWidget(const SizedBox.shrink());
    }, variant: const MacLayoutVariant());

    testWidgets('never paired, asked before the pairing has loaded: today\'s '
        'dialog once it has, with nothing read', (tester) async {
      await boot(user: userA);
      await tapRow(
        tester,
        SemanticsIds.sharingSyncDelete,
        before: const PairingLoading(),
      );
      await tester.pump();
      pairingBloc!.show(const PairingUnpaired());
      await settle(tester, rounds: 2);

      expect(find.text(l10n.syncDeleteCloudConfirmBody), findsOneWidget);
      expect(shareBlocs, 0);
      await answerDialog(tester, SemanticsIds.sheetCancel);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final dialog in dialogs) {
      testWidgets('${dialog.what}: an alert armed, the sentence follows', (
        tester,
      ) async {
        await boot(user: userA, paired: true, overview: holding);
        share.armedByCategory = {'p-night': 2};
        await tapRow(tester, dialog.row);
        await settle(tester, rounds: 4);

        expect(
          find.text('${dialog.body}${dialog.held} $alerts'),
          findsOneWidget,
        );
        expect(share.armedReads, [null]);
        await answerDialog(tester, SemanticsIds.sheetCancel);

        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('${dialog.what}: nothing armed, no alerts sentence', (
        tester,
      ) async {
        await boot(user: userA, paired: true, overview: holding);
        await tapRow(tester, dialog.row);
        await settle(tester, rounds: 4);

        expect(find.text('${dialog.body}${dialog.held}'), findsOneWidget);
        await answerDialog(tester, SemanticsIds.sheetCancel);

        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('${dialog.what}: never paired, today\'s dialog on the '
          'tap\'s own frame, nothing read', (tester) async {
        await boot(user: userA);
        await tapRow(tester, dialog.row);
        await tester.pump();

        expect(find.text(dialog.body), findsOneWidget);
        expect(shareBlocs, 0);
        await settle(tester, rounds: 2);
        expect(find.bySemanticsIdentifier(dialog.confirm), findsOneWidget);
        await answerDialog(tester, SemanticsIds.sheetCancel);

        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('${dialog.what}: a read that never answers holds the tap '
          'only so long, and the dialog opens without the sentence', (
        tester,
      ) async {
        await boot(user: userA, paired: true, overview: holding);
        share.armedByCategory = {'p-night': 2};
        share.armedHold = Completer<void>();
        await tapRow(tester, dialog.row);
        await tester.pump();
        await tester.tap(find.bySemanticsIdentifier(dialog.row));
        await settle(tester, rounds: 2);
        expect(find.bySemanticsIdentifier(dialog.confirm), findsNothing);

        await tester.pump(SyncLimits.stopConfirmShareRead);
        await settle(tester, rounds: 2);
        expect(find.text('${dialog.body}${dialog.held}'), findsOneWidget);
        expect(find.bySemanticsIdentifier(dialog.confirm), findsOneWidget);
        await answerDialog(tester, SemanticsIds.sheetCancel);

        share.armedHold!.complete();
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  group('stop syncing while paired (D25)', () {
    const bound = SyncStatus(
      binding: SyncBinding(
        spaceId: 'space-1',
        ownerUid: 'uid-a',
        accountUid: 'uid-a',
      ),
    );

    Future<void> openStop(WidgetTester tester) async {
      await pumpPage(tester);
      syncBloc!.show(const SyncSignedIn(userA, status: bound));
      await settle(tester, rounds: 4);
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.sharingSyncStop),
      );
      await settle(tester, rounds: 4);
    }

    testWidgets('sharing something, the confirmation adds what the partner '
        'keeps', (tester) async {
      await boot(
        user: userA,
        paired: true,
        overview: const ShareOverview(
          categories: [
            CalendarCategory(
              id: 'work',
              name: 'Work',
              colorValue: 0xFF1E88E5,
              iconKey: 'event',
              sortOrder: 0,
              isBuiltIn: false,
            ),
          ],
        ),
      );
      await openStop(tester);

      expect(
        find.text(
          '${l10n.syncStopConfirmBody} '
          '${l10n.syncStopSharingLine(userB.displayName!)}',
        ),
        findsOneWidget,
      );
      await answerDialog(tester, SemanticsIds.sheetCancel);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('paired and sharing nothing, the confirmation is today\'s', (
      tester,
    ) async {
      await boot(user: userA, paired: true);
      await openStop(tester);

      expect(find.text(l10n.syncStopConfirmBody), findsOneWidget);
      await answerDialog(tester, SemanticsIds.sheetCancel);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // Review 15: the sentence is the database's answer at the tap, never a
    // state whose first read has not landed.
    group('asked at the tap', () {
      const sharing = ShareOverview(
        categories: [
          CalendarCategory(
            id: 'work',
            name: 'Work',
            colorValue: 0xFF1E88E5,
            iconKey: 'event',
            sortOrder: 0,
            isBuiltIn: false,
          ),
        ],
      );
      Finder confirm() =>
          find.bySemanticsIdentifier(SemanticsIds.sharingSyncStopConfirm);
      Finder stop() => find.bySemanticsIdentifier(SemanticsIds.sharingSyncStop);

      Future<void> showBound(WidgetTester tester) async {
        await pumpPage(tester);
        syncBloc!.show(const SyncSignedIn(userA, status: bound));
        await settle(tester, rounds: 4);
      }

      testWidgets('tapped before the first read landed, the confirmation '
          'waits for it and says what the partner keeps — once, however '
          'often it is tapped', (tester) async {
        await boot(user: userA, paired: true, overview: sharing);
        shareGate = Completer<void>();
        await showBound(tester);

        await tester.tap(stop());
        await tester.pump();
        await tester.tap(stop());
        await settle(tester, rounds: 2);
        expect(confirm(), findsNothing, reason: 'the read has not landed');

        shareGate!.complete();
        await settle(tester, rounds: 4);
        expect(
          find.text(
            '${l10n.syncStopConfirmBody} '
            '${l10n.syncStopSharingLine(userB.displayName!)}',
          ),
          findsOneWidget,
        );
        expect(confirm(), findsOneWidget);
        await answerDialog(tester, SemanticsIds.sheetCancel);
        expect(confirm(), findsNothing);
        expect(syncBloc!.events, isNot(contains(const StopSyncingRequested())));

        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('a read that never lands holds the tap only so long: the '
          'confirmation opens without the sentence', (tester) async {
        await boot(user: userA, paired: true, overview: sharing);
        shareGate = Completer<void>();
        await showBound(tester);

        await tester.tap(stop());
        await tester.pump(SyncLimits.stopConfirmShareRead);
        await settle(tester, rounds: 2);
        expect(find.text(l10n.syncStopConfirmBody), findsOneWidget);
        await answerDialog(tester, SemanticsIds.sheetCancel);

        shareGate!.complete();
        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('a wait that ran out leaves no listener on the share bloc', (
        tester,
      ) async {
        await boot(user: userA, paired: true, overview: sharing);
        shareGate = Completer<void>();
        await showBound(tester);
        final before = pageShare!.listeners;

        await tester.tap(stop());
        await tester.pump();
        expect(pageShare!.listeners, before + 1, reason: 'the tap waits');
        await tester.pump(SyncLimits.stopConfirmShareRead);
        await settle(tester, rounds: 2);
        expect(confirm(), findsOneWidget);
        expect(pageShare!.listeners, before);
        await answerDialog(tester, SemanticsIds.sheetCancel);

        shareGate!.complete();
        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('a load that failed is an answer: the confirmation opens on '
          'the tap\'s own frame, without the sentence', (tester) async {
        await boot(user: userA, paired: true, overview: sharing);
        shareFails = true;
        await showBound(tester);
        expect(pageShare!.state, isA<ShareLoadFailed>());

        await tester.tap(stop());
        await tester.pump();
        expect(find.text(l10n.syncStopConfirmBody), findsOneWidget);
        await settle(tester, rounds: 2);
        await answerDialog(tester, SemanticsIds.sheetCancel);

        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('the Sharing page opened during the wait: the tap is '
          'dropped, and the next one asks', (tester) async {
        await boot(user: userA, paired: true, overview: sharing);
        shareGate = Completer<void>();
        await showBound(tester);

        await tester.tap(stop());
        await tester.pump();
        await tester.tap(
          find.bySemanticsIdentifier(SemanticsIds.sharingPaired),
        );
        await settle(tester, rounds: 2);
        expect(find.byType(SharingPage), findsOneWidget);

        shareGate!.complete();
        await settle(tester, rounds: 4);
        expect(confirm(), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);

        Navigator.of(tester.element(find.byType(SharingPage))).pop();
        await settle(tester);
        expect(find.byType(SharingPage), findsNothing);
        expect(
          confirm(),
          findsNothing,
          reason: 'the dropped tap stays dropped',
        );

        await tester.tap(stop());
        await settle(tester, rounds: 4);
        expect(confirm(), findsOneWidget);
        await answerDialog(tester, SemanticsIds.sheetCancel);

        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('the ended notice raised during the wait stays alone: the '
          'tap is dropped', (tester) async {
        await boot(user: userA, paired: true, overview: sharing);
        shareGate = Completer<void>();
        await showBound(tester);

        await tester.tap(stop());
        await tester.pump();
        pairingBloc!.show(PairingEnded(partnerName: userB.displayName));
        await settle(tester, rounds: 2);
        expect(notice(), findsOneWidget);

        shareGate!.complete();
        await settle(tester, rounds: 4);
        expect(confirm(), findsNothing);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(notice(), findsOneWidget);

        await answerDialog(tester, SemanticsIds.sharingEndedNoticeClose);
        expect(find.byType(AlertDialog), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('never paired, the confirmation opens on the tap\'s own '
          'frame and builds no share bloc', (tester) async {
        await boot(user: userA);
        await showBound(tester);

        await tester.tap(stop());
        await tester.pump();
        // Built on that frame; its fade has not yet given it semantics.
        expect(find.text(l10n.syncStopConfirmBody), findsOneWidget);
        expect(shareBlocs, 0);
        await settle(tester, rounds: 2);
        await answerDialog(tester, SemanticsIds.sheetCancel);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    });
  });

  // Design review 15: the Pairing row's words on the app's own grounds.
  group('the paired row\'s text contrast', () {
    setUpAll(loadGoldenFonts);

    for (final dark in [false, true]) {
      testWidgets('meets the text-contrast guideline in the '
          '${dark ? 'dark' : 'light'} theme', (tester) async {
        final handle = tester.ensureSemantics();
        await boot(user: userA, paired: true);
        await pumpPage(
          tester,
          size: const Size(412, 2400),
          theme: dark ? AppTheme.dark() : AppTheme.light(),
        );
        expect(
          find.bySemanticsIdentifier(SemanticsIds.sharingPaired),
          findsOneWidget,
        );

        await expectLater(tester, meetsGuideline(textContrastGuideline));

        await tester.pumpWidget(const SizedBox.shrink());
        handle.dispose();
      });
    }
  });

  group('cancelled confirmations', () {
    testWidgets('sign out while paired asks first; cancel sends nothing and '
        'keeps the account', (tester) async {
      await boot(user: userA, paired: true);
      await pumpPage(tester);
      final syncEvents = [...syncBloc!.events];
      final pairingEvents = [...pairingBloc!.events];

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sharingSignOut));
      await settle(tester);
      expect(
        find.text(l10n.pairingSignOutConfirm(userB.displayName!)),
        findsOneWidget,
      );
      await answerDialog(tester, SemanticsIds.sheetCancel);

      expect(find.byType(AlertDialog), findsNothing);
      expect(syncBloc!.events, syncEvents);
      expect(pairingBloc!.events, pairingEvents);
      expect(auth.currentUser, userA);
      expect(syncBloc!.state, isA<SyncSignedIn>());
      expect(pairingBloc!.state, isA<PairingPaired>());

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // The whole row signs out, so it asks with no pair too.
    testWidgets('sign out with no pair asks first; cancel sends nothing, yes '
        'signs out', (tester) async {
      await boot(user: userA);
      await pumpPage(tester);
      expect(pairingBloc!.state, isNot(isA<PairingPaired>()));
      final syncEvents = [...syncBloc!.events];

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sharingSignOut));
      await settle(tester);
      expect(find.text(l10n.signOutConfirm), findsOneWidget);
      await answerDialog(tester, SemanticsIds.sheetCancel);

      expect(find.byType(AlertDialog), findsNothing);
      expect(syncBloc!.events, syncEvents);
      expect(auth.currentUser, userA);
      expect(syncBloc!.state, isA<SyncSignedIn>());

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sharingSignOut));
      await settle(tester);
      await answerDialog(tester, SemanticsIds.sheetConfirm);

      expect(syncBloc!.events.sublist(syncEvents.length), [
        const SignOutRequested(),
      ]);
      expect(auth.currentUser, isNull);
      expect(syncBloc!.state, const SyncSignedOut());

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // Unpair lives on the Sharing page the paired row opens; it acts on
    // this page's pairing bloc.
    testWidgets('unpair asks first; cancel sends nothing and leaves the pair '
        'active on the gateway', (tester) async {
      await boot(user: userA, paired: true);
      await pumpPage(tester);
      final pairingEvents = [...pairingBloc!.events];

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sharingPaired));
      await settle(tester);
      // Unpair is the Sharing page's last row, below a phone's fold.
      final unpair = find.bySemanticsIdentifier(SemanticsIds.sharingUnpair);
      await tester.scrollUntilVisible(
        unpair,
        200,
        scrollable: find
            .descendant(
              of: find.bySemanticsIdentifier(SemanticsIds.sharingPageList),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump();
      await tester.tap(unpair);
      await settle(tester);
      expect(
        find.text(
          '${l10n.pairingUnpairConfirm(userB.displayName!)} '
          '${l10n.pairingRepairHint}',
        ),
        findsOneWidget,
      );
      await answerDialog(tester, SemanticsIds.sheetCancel);

      expect(find.byType(AlertDialog), findsNothing);
      expect(pairingBloc!.events, pairingEvents);
      expect(gateway.endedPairs, isEmpty);
      expect(gateway.pairs.values.single.isActive, isTrue);
      final stored = await tester.runAsync(settings.getPairingSettings);
      expect(stored!.pairId, gateway.pairs.keys.single);
      expect(pairingBloc!.state, isA<PairingPaired>());

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('where your data is stored (cloud-multi-user-roadmap §9 R2)', () {
    const row = SemanticsIds.sharingDataNotice;

    Finder byId(String id) => find.bySemanticsIdentifier(id);

    Future<void> reveal(WidgetTester tester, Finder target) async {
      await tester.scrollUntilVisible(
        target,
        200,
        scrollable: find
            .descendant(
              of: byId(SemanticsIds.sharingList),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump();
    }

    testWidgets('signed out, the Privacy section is there under Pairing: one '
        'row, its title over the short answer', (tester) async {
      await boot();
      await pumpPage(tester);
      await reveal(tester, byId(row));

      for (final text in [l10n.dataNoticeTitle, l10n.dataNoticeDesc]) {
        expect(
          find.descendant(of: byId(row), matching: find.text(text)),
          findsOneWidget,
        );
      }
      expect(
        tester.getRect(byId(row)).top,
        greaterThanOrEqualTo(
          tester.getRect(find.text(l10n.pairingSignInFirst)).bottom,
        ),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('signed in and paired, its tap opens the whole notice — '
        'every paragraph, for the place the build states — and Close closes '
        'it; neither bloc hears of it', (tester) async {
      await boot(user: userA, paired: true);
      await pumpPage(tester);
      final syncEvents = [...syncBloc!.events];
      final pairingEvents = [...pairingBloc!.events];
      await reveal(tester, byId(row));
      expect(
        tester.getRect(byId(row)).top,
        greaterThanOrEqualTo(
          tester.getRect(byId(SemanticsIds.sharingPaired)).bottom,
        ),
      );

      await tester.tap(byId(row));
      await settle(tester);

      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.text(l10n.dataNoticeTitle)),
        findsOneWidget,
      );
      final paragraphs = dataNoticeParagraphs(l10n);
      // Whichever place the build states: the page follows it, and both
      // places' words are pinned in `test/utils/data_notice_test.dart`.
      expect(
        paragraphs,
        contains(switch (CloudDataRegion.current) {
          CloudDataRegion.unitedStates => l10n.dataNoticeCloudUs,
          CloudDataRegion.europeanUnion => l10n.dataNoticeCloudEu,
        }),
      );
      expect(
        paragraphs.join('\n\n'),
        contains('${l10n.dataNoticePartner}\n\n${l10n.dataNoticeShared}'),
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.text(paragraphs.join('\n\n')),
        ),
        findsOneWidget,
      );

      await answerDialog(tester, SemanticsIds.sharingDataNoticeClose);

      expect(dialog, findsNothing);
      expect(syncBloc!.events, syncEvents);
      expect(pairingBloc!.events, pairingEvents);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('it is found by what a person would type: privacy, gdpr, '
        'server', (tester) async {
      await boot(user: userA);
      await pumpPage(tester);

      for (final word in ['privacy', 'gdpr', 'server']) {
        await tester.enterText(find.byType(TextField), word);
        await settle(tester, rounds: 4);

        expect(byId(row), findsOneWidget, reason: word);
        expect(byId(SemanticsIds.sharingSync), findsNothing, reason: word);
      }

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('without sync nothing can leave the device, and there is no '
        'Privacy section', (tester) async {
      await boot(available: false);
      await pumpPage(tester);

      expect(syncBloc!.state, const SyncUnavailable());
      expect(byId(row), findsNothing);
      expect(find.text(l10n.dataNoticeTitle), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('the help in the bar (D49)', () {
    Finder byId(String id) => find.bySemanticsIdentifier(id);

    List<SettingsSectionData> sections(WidgetTester tester) => tester
        .widget<SettingsSectionList>(find.byType(SettingsSectionList))
        .sections;

    /// The ids of the entries of the section titled [title].
    List<String?> idsOf(WidgetTester tester, String title) => [
      for (final entry in sections(
        tester,
      ).singleWhere((s) => s.title == title).entries)
        entry.identifier,
    ];

    /// The help is the bar's button, a 48 dp target under the shared
    /// tooltip; the list holds no help row and no "How it works" header,
    /// so it still ends with the held-back and deletion sections (H2).
    void expectHelpInBar(WidgetTester tester) {
      final button = find.descendant(
        of: byId(SemanticsIds.sharingSyncHow),
        matching: find.byType(IconButton),
      );
      expect(
        find.descendant(of: find.byType(AppBar), matching: button),
        findsOneWidget,
      );
      final size = tester.getSize(button);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(
        tester.widget<IconButton>(button).tooltip,
        l10n.syncGuideHowSyncWorks,
      );

      for (final section in sections(tester)) {
        expect(section.title, isNot(l10n.calendarGuideHowItWorks));
        for (final entry in section.entries) {
          expect(entry.identifier, isNot(SemanticsIds.sharingSyncHow));
        }
      }
      expect(
        find.text(l10n.calendarGuideHowItWorks.toUpperCase()),
        findsNothing,
      );
    }

    testWidgets('unbound, the help is a button in the bar that opens the '
        'sync book\'s hub; the Sync and Pairing sections end with their own '
        'rows', (tester) async {
      await boot(user: userA);
      await pumpPage(tester);

      expectHelpInBar(tester);
      expect(idsOf(tester, l10n.syncSection).last, SemanticsIds.sharingSync);
      expect(idsOf(tester, l10n.pairingSection), [SemanticsIds.sharingPair]);

      await tester.tap(byId(SemanticsIds.sharingSyncHow));
      await settle(tester);
      expect(byId(SemanticsIds.guideBook('sync')), findsOneWidget);
      await tester.pageBack();
      await settle(tester);
      expect(byId(SemanticsIds.sharingList), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('bound and paired, the Sync section ends with Delete cloud '
        'copy and the Pairing section is the paired row; with a deletion '
        'pending, that section ends the list and the help stays in the bar', (
      tester,
    ) async {
      await boot(user: userA, paired: true);
      await pumpPage(tester);
      const binding = SyncBinding(
        spaceId: 'space-1',
        ownerUid: 'uid-a',
        accountUid: 'uid-a',
      );
      syncBloc!.show(
        const SyncSignedIn(userA, status: SyncStatus(binding: binding)),
      );
      await settle(tester, rounds: 4);

      expect(
        idsOf(tester, l10n.syncSection).last,
        SemanticsIds.sharingSyncDelete,
      );
      expect(idsOf(tester, l10n.pairingSection), [SemanticsIds.sharingPaired]);
      expectHelpInBar(tester);

      // A copy left half deleted brings the deletion section, the list's
      // last; the bar is untouched.
      syncBloc!.show(
        SyncSignedIn(
          userA,
          status: const SyncStatus(binding: binding),
          deletion: SyncDeletionStatus(
            accountUid: userA.uid,
            pending: const [
              SyncPendingDeletion(
                space: SyncSpaceRef(ownerUid: 'uid-a', spaceId: 'space-9'),
                spaceName: 'Phone',
              ),
            ],
          ),
        ),
      );
      await settle(tester, rounds: 4);
      expect(sections(tester).last.title, l10n.syncDeletionSection);
      expectHelpInBar(tester);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('without sync the bar still carries the help, and it still '
        'opens the sync book\'s hub', (tester) async {
      await boot(available: false);
      await pumpPage(tester);

      expectHelpInBar(tester);
      expect(
        sections(tester).where((s) => s.title == l10n.pairingSection),
        isEmpty,
      );
      await tester.tap(byId(SemanticsIds.sharingSyncHow));
      await settle(tester);
      expect(byId(SemanticsIds.guideBook('sync')), findsOneWidget);
      await tester.pageBack();
      await settle(tester);
      expect(byId(SemanticsIds.sharingList), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    group('a pair made while the page waits to open Sharing', () {
      Future<void> openSheet(WidgetTester tester) async {
        await tester.tap(byId(SemanticsIds.sharingPair));
        await settle(tester);
        expect(byId(SemanticsIds.pairingHow), findsOneWidget);
      }

      testWidgets('with the pairing sheet on top, the sheet closes and '
          'Sharing opens over the page, as before', (tester) async {
        await boot(user: userA);
        await pumpPage(tester, openSharing: true);
        await openSheet(tester);

        pairingBloc!.show(const PairingPaired());
        await settle(tester);

        expect(find.byType(SharingPage), findsOneWidget);
        expect(byId(SemanticsIds.pairingHow), findsNothing);
        Navigator.of(tester.element(find.byType(SharingPage))).pop();
        await settle(tester);
        expect(byId(SemanticsIds.sharingList), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
      });

      // A sheet or a dialog the page raised is no page over it.
      testWidgets('with a dialog of the page on top, Sharing opens over the '
          'page, as before', (tester) async {
        await boot(user: userA);
        await pumpPage(tester, openSharing: true);
        unawaited(
          showDialog<void>(
            context: tester.element(byId(SemanticsIds.sharingList)),
            builder: (_) => const AlertDialog(content: Text('asking')),
          ),
        );
        await settle(tester);
        expect(find.text('asking'), findsOneWidget);

        pairingBloc!.show(const PairingPaired());
        await settle(tester);

        expect(find.byType(SharingPage), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('with the guide opened over the sheet, nothing is pushed '
          'over the guide, the ask is dropped, and back lands on the page', (
        tester,
      ) async {
        await boot(user: userA);
        await pumpPage(tester, openSharing: true);
        await openSheet(tester);
        await tester.tap(byId(SemanticsIds.pairingHow));
        await settle(tester);
        final guide = byId(SemanticsIds.guideBookTopic('sync', 'pair'));
        expect(guide, findsOneWidget);

        pairingBloc!.show(const PairingPaired());
        await settle(tester);

        expect(find.byType(SharingPage), findsNothing);
        expect(guide, findsOneWidget);

        await tester.pageBack();
        await settle(tester);
        expect(byId(SemanticsIds.pairingHow), findsNothing);
        expect(byId(SemanticsIds.sharingList), findsOneWidget);
        expect(find.byType(SharingPage), findsNothing);

        // The ask was dropped: a later paired state opens nothing.
        pairingBloc!.show(const PairingPaired(busy: true));
        await settle(tester, rounds: 3);
        pairingBloc!.show(const PairingPaired());
        await settle(tester);
        expect(find.byType(SharingPage), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    });
  });

  // An indeterminate bar never settles: these cases pump by time, never
  // `pumpAndSettle`, while it runs.
  group('the activity bar under the app bar', () {
    const binding = SyncBinding(
      spaceId: 'space-1',
      ownerUid: 'uid-a',
      accountUid: 'uid-a',
    );
    const idle = SyncStatus(binding: binding);
    const pulling = SyncStatus(
      binding: binding,
      activity: SyncActivity.pulling,
    );

    /// Past the bar's least visible time and through its fade, whose ticker
    /// starts counting on the frame after the one that hid the bar and whose
    /// controller is done only once past its duration.
    Future<void> outlast(WidgetTester tester) async {
      await tester.pump(AppBarMetrics.activityBarMinVisible);
      await tester.pump();
      await tester.pump(AppBarMetrics.activityBarFade * 2);
    }

    Finder indicator() => find.descendant(
      of: find.byType(SyncActivityBar),
      matching: find.byType(LinearProgressIndicator),
    );

    Future<void> show(WidgetTester tester, SyncState state) async {
      syncBloc!.show(state);
      await settle(tester, rounds: 2);
    }

    testWidgets('bound and idle, the bar holds its place with nothing in it', (
      tester,
    ) async {
      await boot(user: userA);
      await pumpPage(tester);
      await show(tester, const SyncSignedIn(userA, status: idle));
      await outlast(tester);

      expect(find.byType(SyncActivityBar), findsOneWidget);
      expect(indicator(), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final activity in [SyncActivity.pulling, SyncActivity.pushing]) {
      testWidgets('a run that is ${activity.name} shows the bar, '
          'indeterminate', (tester) async {
        await boot(user: userA);
        await pumpPage(tester);
        await show(
          tester,
          SyncSignedIn(
            userA,
            status: SyncStatus(binding: binding, activity: activity),
          ),
        );

        expect(indicator(), findsOneWidget);
        expect(
          tester.widget<LinearProgressIndicator>(indicator()).value,
          isNull,
        );

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('a step in flight shows the bar, indeterminate', (
      tester,
    ) async {
      await boot(user: userA);
      await pumpPage(tester);
      await show(
        tester,
        const SyncSignedIn(userA, status: idle, stepInFlight: true),
      );

      expect(indicator(), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(indicator()).value, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a sign-in in flight shows the bar', (tester) async {
      await boot(user: userA);
      await pumpPage(tester);
      await show(tester, const SyncSigningIn());

      expect(indicator(), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(indicator()).value, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a cutover with a known total fills the bar by its phase', (
      tester,
    ) async {
      await boot(user: userA);
      await pumpPage(tester);
      await show(
        tester,
        const SyncSignedIn(
          userA,
          status: SyncStatus(
            binding: binding,
            activity: SyncActivity.pulling,
            updating: true,
            updatingTotal: 40,
            downloadedRows: 10,
          ),
        ),
      );

      expect(tester.widget<LinearProgressIndicator>(indicator()).value, 0.25);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a failure after a pulling status ends the bar once its hold '
        'has passed: the run is read off the state, never the last status', (
      tester,
    ) async {
      await boot(user: userA);
      await pumpPage(tester);
      await show(tester, const SyncSignedIn(userA, status: pulling));
      expect(indicator(), findsOneWidget);

      await show(tester, const SyncFailure(AuthError.offline));
      expect(indicator(), findsOneWidget);
      await outlast(tester);
      expect(indicator(), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('shown or hidden, the search field and the status row keep '
        'their rects, and a tap on the field lands while it shows', (
      tester,
    ) async {
      await boot(user: userA);
      await pumpPage(tester);
      final field = find.byType(SettingsSearchField);
      final status = find.bySemanticsIdentifier(SemanticsIds.sharingSyncStatus);

      // The same idle state on both sides, the bar held by its least
      // visible time on the first: only the bar differs.
      await show(tester, const SyncSignedIn(userA, status: pulling));
      await show(tester, const SyncSignedIn(userA, status: idle));
      expect(indicator(), findsOneWidget);
      final shownField = tester.getRect(field);
      final shownStatus = tester.getRect(status);

      await outlast(tester);
      expect(indicator(), findsNothing);
      expect(tester.getRect(field), shownField);
      expect(tester.getRect(status), shownStatus);

      await show(tester, const SyncSignedIn(userA, status: pulling));
      expect(indicator(), findsOneWidget);
      await tester.tap(
        find.descendant(of: field, matching: find.byType(TextField)),
      );
      await tester.pump();
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('smoke', () {
    // Measured with Roboto: the test font's square glyphs are about twice as
    // wide, and would report overflows no device shows.
    setUpAll(loadGoldenFonts);

    Future<List<FlutterErrorDetails>> pumpSmall(WidgetTester tester) =>
        layoutErrorsDuring(
          () => pumpPage(
            tester,
            size: const Size(360, 780),
            locale: const Locale('de'),
            textScale: 2.0,
          ),
        );

    /// The title of every action row — of the one row with the id [under]
    /// when given — laid out: its width, and whether that width holds its
    /// longest word — a narrower one breaks mid-word.
    List<({double width, bool wholeWords})> actionTitles(
      WidgetTester tester, {
      String? under,
    }) => [
      for (final tile in tester.widgetList<SettingsYieldingTile>(
        under == null
            ? find.byType(SettingsYieldingTile)
            : find.descendant(
                of: find.bySemanticsIdentifier(under),
                matching: find.byType(SettingsYieldingTile),
              ),
      ))
        for (final paragraph in tester.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.byWidget(tile.title),
            matching: find.byType(RichText),
          ),
        ))
          (
            width: paragraph.size.width,
            wholeWords:
                paragraph.size.width + 0.5 >=
                paragraph.getMinIntrinsicWidth(double.infinity),
          ),
    ];

    testWidgets('signed out, de 2.0 on 360 × 780 fits with no exception', (
      tester,
    ) async {
      await boot();
      final errors = await pumpSmall(tester);

      expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('signed in and paired, de 2.0 on 360 × 780 fits with no '
        'exception', (tester) async {
      await boot(user: userA, paired: true);
      final errors = await pumpSmall(tester);

      expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      expect(tester.takeException(), isNull);
      // The row S5 named for its trailing button, Abmelden, now a value
      // that yields to the title. Kopplung aufheben moved onto the Sharing
      // page; the paired row below the first screen, which opens it, is
      // walked to and laid out whole.
      final signOut = actionTitles(tester, under: SemanticsIds.sharingSignOut);
      expect(signOut, hasLength(1));
      await tester.scrollUntilVisible(
        find.bySemanticsIdentifier(SemanticsIds.sharingPaired),
        200,
        scrollable: find
            .descendant(
              of: find.bySemanticsIdentifier(SemanticsIds.sharingList),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (final title in signOut) {
        expect(title.width, greaterThan(0));
        expect(title.wholeWords, isTrue);
      }
      expect(
        tester
            .getSize(find.bySemanticsIdentifier(SemanticsIds.sharingPaired))
            .height,
        lessThan(780),
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // Pinned at S0 as the title laid out zero dp wide beside "Erneut
    // versuchen", a 235 dp trailing button, one glyph a line in a row about
    // 2,700 dp tall (S5). The action is now the row's value, which goes
    // under the description when the title needs the width.
    testWidgets('a failed sign-in, de 2.0 on 360 × 780 keeps the account '
        'title whole', (tester) async {
      await boot(offline: true);
      final errors = await layoutErrorsDuring(() async {
        await pumpPage(
          tester,
          size: const Size(360, 780),
          locale: const Locale('de'),
          textScale: 2.0,
        );
        await tester.tap(find.byIcon(Icons.login_rounded));
        await settle(tester);
      });

      expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      expect(tester.takeException(), isNull);
      expect(syncBloc!.state, const SyncFailure(AuthError.offline));
      final titles = actionTitles(tester);
      expect(titles, hasLength(1));
      expect(titles.single.width, greaterThan(0));
      expect(titles.single.wholeWords, isTrue);
      final de = lookupAppLocalizations(const Locale('de'));
      expect(find.text(de.signInFailed), findsOneWidget);
      expect(
        tester
            .getSize(find.bySemanticsIdentifier(SemanticsIds.sharingRetry))
            .height,
        lessThan(780),
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a failed sign-out, de 2.0 on 360 × 780 keeps the account '
        'title whole and offers the sign-out again (review RC3-9)', (
      tester,
    ) async {
      await boot(user: userA);
      auth.signOutError = const AuthException(AuthError.unknown);
      final errors = await layoutErrorsDuring(() async {
        await pumpPage(
          tester,
          size: const Size(360, 780),
          locale: const Locale('de'),
          textScale: 2.0,
        );
        final row = find.bySemanticsIdentifier(SemanticsIds.sharingSignOut);
        await tester.ensureVisible(row);
        await tester.tap(row);
        await settle(tester);
        await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetConfirm));
        await settle(tester);
      });

      expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      expect(tester.takeException(), isNull);
      expect(
        syncBloc!.state,
        const SyncFailure(
          AuthError.unknown,
          action: SyncAccountAction.signOut,
          user: userA,
        ),
      );
      final titles = actionTitles(tester);
      expect(titles, hasLength(1));
      expect(titles.single.width, greaterThan(0));
      expect(titles.single.wholeWords, isTrue);
      final de = lookupAppLocalizations(const Locale('de'));
      expect(find.text(de.authSignOutFailed), findsOneWidget);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.sharingRetry),
        findsNothing,
      );
      expect(
        tester
            .getSize(find.bySemanticsIdentifier(SemanticsIds.sharingSignOut))
            .height,
        lessThan(780),
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
