import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse, Tristate;

import 'package:drift/drift.dart'
    show BatchedStatements, QueryExecutor, TransactionExecutor, Value;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_constants.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/category_profiles.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/category_alert.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/share_overview.dart';
import 'package:anta/models/share_settings.dart';
import 'package:anta/pages/calendar_categories_page.dart';
import 'package:anta/services/alert_scheduler.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_palette_service.dart';
import 'package:anta/services/category_profile_service.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/app_dialogs.dart';
import 'package:anta/widgets/category_delete_sheet.dart';
import 'package:anta/widgets/category_editor_sheet.dart';
import 'package:anta/widgets/category_goal_sheet.dart';
import 'package:anta/widgets/category_kind_sheet.dart';
import 'package:anta/widgets/category_picker_sheet.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/cut_text_tooltip.dart';
import 'package:anta/widgets/event_avatar.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/icon_picker_sheet.dart';
import 'package:anta/widgets/settings_reorder.dart';
import 'package:anta/widgets/settings_search_field.dart';
import 'package:anta/widgets/shared_category_sheet.dart';
import 'package:anta/widgets/toolbar_title.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/fake_share_service.dart';
import 'support/shell_harness.dart';

const _place = NavDestination(NavDestinationKind.calendarCategories);
const _maria = ShareAudience(id: 'pair-1', displayName: 'Maria', members: []);

/// Categories in the Mac's window: one toolbar with the search at its end,
/// flat rows with the keys of the notes lists, its sheets beside their rows,
/// and what the ways of leaving that the phone has not do to a write under way
/// (`docs/macos-counters-charts.md`, row 6; §7 of its spec).
///
/// Over the real service and an in-memory database, whose writes a case can
/// hold.
void main() {
  final l10n = AppLocalizationsEn();
  late AppDatabase db;
  late CategoryService service;
  late _Store statements;
  late _Share share;
  late EventAlertService alerts;

  /// Three of the person's own, made in this order after the built-in ones.
  late CalendarCategory climbing;
  late CalendarCategory garden;
  late CalendarCategory reading;

  Finder byId(String id) => find.bySemanticsIdentifier(id);
  Finder rowOf(String id) => byId(SemanticsIds.categoryRow(id));
  Finder menuOf(String id) => byId(SemanticsIds.categoryRowMenu(id));
  Finder shellOf(String id) =>
      find.ancestor(of: rowOf(id), matching: find.byType(ContentRowShell));
  Finder handleOf(String id) => find.descendant(
    of: shellOf(id),
    matching: find.byIcon(Icons.drag_handle),
  );
  Finder partnerRowOf(String id) => find.ancestor(
    of: byId(SemanticsIds.categoryPartnerRow(id)),
    matching: find.byType(ContentRowShell),
  );
  Finder searchText() => find.descendant(
    of: byId(SemanticsIds.categorySearch),
    matching: find.byType(EditableText),
  );

  setUpAll(loadGoldenFonts);

  setUp(() async {
    CategoryService.reset();
    CalendarEventService.reset();
    CalendarPaletteService.reset();
    CategoryProfileService.reset();
    EventAlertService.reset();
    SettingsService.reset();
    statements = _Store();
    db = await openTestDatabase(interceptor: statements);
    service = await CategoryService.forTesting(db);
    await CalendarEventService.forTesting(db);
    SettingsService.forTesting(db);
    await CategoryProfileService.forTesting(db);
    alerts = await EventAlertService.forTesting(db);
    share = _Share();
    Future<CalendarCategory> make(String name) =>
        service.create(name: name, colorValue: 0xFF112233, iconKey: 'event');
    climbing = await make('Climbing');
    garden = await make('Garden');
    reading = await make('Reading');
    GetIt.I.registerSingleton<UnsavedWorkRegistry>(UnsavedWorkRegistry());
  });

  tearDown(() async {
    await GetIt.I.reset();
    statements.onStatement = null;
    CategoryService.reset();
    CalendarEventService.reset();
    CalendarPaletteService.reset();
    CategoryProfileService.reset();
    EventAlertService.reset();
    SettingsService.reset();
    await db.close();
  });

  /// Lets a write end, and what it shows settle.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ShellHarness> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    bool dark = false,
  }) async {
    final shell = ShellHarness();
    await shell.pump(
      tester,
      surface: surface,
      locale: locale,
      builder: (context, child) => Theme(
        data: dark ? AppTheme.dark() : AppTheme.light(),
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    );
    unawaited(
      shell.open(
        _place,
        page: CalendarCategoriesPage(
          shareService: () async => share,
          openSyncSettings: (_) async {},
        ),
      ),
    );
    await settle(tester);
    return shell;
  }

  /// A category of the partner's with one event, as a shared read stores it.
  Future<String> addTheirs(WidgetTester tester) async {
    late final String id;
    await tester.runAsync(() async {
      id = (await service.create(
        name: 'Choir',
        colorValue: 0xFF3949AB,
        iconKey: 'work',
      )).id;
      await db.customStatement(
        "UPDATE calendar_categories SET owner_id = 'partner' WHERE id = '$id'",
      );
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
      await service.reload();
    });
    share
      ..emit(const ShareReady(_maria))
      ..shareOverview = ShareOverview(
        partnerCategories: [
          PartnerSharedCategory(
            category: CalendarCategories.byId(id)!,
            joinsMine: false,
            shown: true,
            eventCount: 0,
          ),
        ],
      );
    return id;
  }

  Future<void> addEvent(WidgetTester tester, String category) =>
      tester.runAsync(
        () => db.calendarEventDao.upsert(
          CalendarEventsCompanion.insert(
            id: 'e-$category',
            title: 'Event',
            category: category,
            startDate: DateTime.utc(2026, 8, 1),
            ruleKind: 'oneTime',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ),
      );

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? held,
  }) async {
    if (held != null) await tester.sendKeyDownEvent(held);
    await tester.sendKeyEvent(key);
    if (held != null) await tester.sendKeyUpEvent(held);
    await tester.pump();
  }

  Future<void> choose(WidgetTester tester, String item) async {
    await tester.tap(byId(item));
    await tester.pump();
    await settle(tester);
  }

  /// The one row that is ringed, by its id.
  String? ringed(WidgetTester tester) => tester
      .widgetList<ContentRowShell>(find.byType(ContentRowShell))
      .where((row) => row.flat!.rings.isRinged(row.flat!.id))
      .map((row) => row.flat!.id)
      .singleOrNull;

  List<String> order() => [for (final c in service.categories) c.id];

  AppCommandBinding? command(AppCommandId id) =>
      AppCommands.instance.bindingOf(id);

  bool isOn(AppCommandId id) => command(id)?.isEnabled() ?? false;

  bool isItemOn(WidgetTester tester, String item) =>
      tester
          .getSemantics(byId(item))
          .getSemanticsData()
          .flagsCollection
          .isEnabled ==
      Tristate.isTrue;

  FormPanelRoute<dynamic>? panelOf(WidgetTester tester, Finder sheet) {
    final route = ModalRoute.of(tester.element(sheet));
    return route is FormPanelRoute ? route : null;
  }

  bool isPopover(WidgetTester tester, Finder sheet) =>
      ModalRoute.of(tester.element(sheet)) is FormPopoverRoute;

  /// [settle] in a tenth of its time, for what stands under a limit of the
  /// app's own; [each] is asked after every frame.
  Future<void> drain(WidgetTester tester, {VoidCallback? each}) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      each?.call();
    }
  }

  /// Whether none of the words under [parts] is cut.
  bool isWhole(WidgetTester tester, Finder parts) => tester
      .renderObjectList<RenderParagraph>(
        find.descendant(of: parts, matching: find.byType(RichText)),
      )
      .every((words) => !words.didExceedMaxLines);

  /// My rows from the top down.
  List<String> shownOrder(WidgetTester tester) {
    final rows = find.byType(ContentRowShell);
    final ids = [
      for (final row in tester.widgetList<ContentRowShell>(rows)) row.flat!.id,
    ];
    final tops = {
      for (final (index, id) in ids.indexed)
        id: tester.getTopLeft(rows.at(index)).dy,
    };
    return ids..sort((a, b) => tops[a]!.compareTo(tops[b]!));
  }

  Future<List<String>> storedOrder(WidgetTester tester) async => [
    for (final row in [
      ...(await tester.runAsync(db.calendarCategoryDao.getAll))!,
    ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)))
      row.id,
  ];

  /// Chooses [item] of the menu of the row [id]: ⌃↩ on it, then ↓ to the item,
  /// then Return.
  Future<void> chooseByKeys(WidgetTester tester, String id, String item) async {
    for (var i = 0; ringed(tester) != id; i++) {
      expect(i, lessThan(20), reason: 'the arrows come to the row');
      await press(
        tester,
        i == 0 ? LogicalKeyboardKey.home : LogicalKeyboardKey.arrowDown,
      );
    }
    await press(
      tester,
      LogicalKeyboardKey.enter,
      held: LogicalKeyboardKey.controlLeft,
    );
    await tester.pump(const Duration(milliseconds: 400));
    final row = tester.element(
      find.byWidgetPredicate(
        (row) => row is FormMenuItemRow && row.identifier == item,
      ),
    );
    for (var i = 0; !Focus.of(row).hasFocus; i++) {
      expect(i, lessThan(10), reason: 'the arrows come to the item');
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    await press(tester, LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Moves the row [id] a step down by its menu, without the pointer.
  Future<void> moveDownByKeys(WidgetTester tester, String id) =>
      chooseByKeys(tester, id, SemanticsIds.categoryMenuDown);

  Future<void> dragDown(WidgetTester tester, String id) async {
    final gesture = await tester.startGesture(
      tester.getCenter(handleOf(id)),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, 8));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  /// Names the category of the open form.
  Future<void> name(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: byId(SemanticsIds.categoryEditorName),
        matching: find.byType(EditableText),
      ),
      text,
    );
    await tester.pump();
  }

  /// Makes the category of the open form a workout.
  Future<void> pickKind(WidgetTester tester) async {
    for (final id in [
      SemanticsIds.categoryEditorKind,
      SemanticsIds.categoryKind('workout'),
    ]) {
      await tester.ensureVisible(byId(id));
      await tester.pumpAndSettle();
      await tester.tap(byId(id));
      await tester.pumpAndSettle();
    }
  }

  final form = find.byType(CategoryEditorSheet);
  final delete = find.byType(CategoryDeleteSheet);

  /// Holds every write of the store from here on, until the returned one is
  /// completed.
  Completer<void> hold() => statements.gate = Completer<void>();

  /// ⌘Q as the app takes it: the forms are asked, and then what is out is
  /// waited for. [asks] has what is then still out put to the person, as the
  /// app does.
  List<AppExitResponse> quit({bool asks = false}) {
    final answers = <AppExitResponse>[];
    unawaited(() async {
      answers.add(
        await QuitGuard.instance.mayQuit()
            ? await flushBeforeAppExit(
                unsavedWork: GetIt.I<UnsavedWorkRegistry>(),
                afterwards: const [],
                quitAnyway: asks
                    ? () => AppDialogs.confirmQuitAnyway(
                        AppNavigator.navigatorKey.currentContext!,
                      )
                    : null,
              )
            : AppExitResponse.cancel,
      );
    }());
    return answers;
  }

  group('the page', () {
    for (final surface in const [Size(1280, 800), Size(700, 480)]) {
      testWidgets('has one toolbar over a column of rows under its title, in '
          'a window of ${surface.width.toInt()}', (tester) async {
        await pump(tester, surface: surface);
        final list = tester.getRect(find.byType(CustomScrollView));
        final title = tester.getRect(find.byType(ToolbarTitle));
        final first = service.categories.first.id;
        final row = tester.getRect(shellOf(first));
        final column = math.min(ShellMetrics.contentMaxWidth, list.width);

        expect(find.byType(FloatingActionButton), findsNothing);
        expect(list.right, surface.width, reason: 'the wheel works in all');
        expect(row.left - list.left, 4);
        expect(row.right, list.left + column - 4);
        expect(
          tester.getRect(find.byType(EventAvatar).first).left - list.left,
          22,
        );
        final words = tester.widget<ToolbarTitle>(find.byType(ToolbarTitle));
        expect(words.title, l10n.calendarCategories);
        expect(words.subtitle, '${service.categories.length} categories');
        if (surface.width > 700) expect(title.left - list.left, 22);
        final field = tester.getRect(
          find.ancestor(
            of: searchText(),
            matching: find.byType(PaneSearchField),
          ),
        );
        expect(field.right, surface.width - 12);
        expect(field.width, ShellMetrics.searchFieldWidth);
      });
    }

    for (final locale in AppLocalizations.supportedLocales) {
      for (final dark in [false, true]) {
        testWidgets('fits at 700 × 480 and twice the text in $locale, '
            '${dark ? 'dark' : 'light'}', (tester) async {
          share.emit(const ShareReady(_maria));
          await pump(
            tester,
            surface: const Size(700, 480),
            locale: locale,
            textScale: 2,
            dark: dark,
          );
          expect(tester.takeException(), isNull);
          final bar = [
            tester.getRect(find.byType(ToolbarTitle)),
            tester.getRect(byId(SemanticsIds.categoryAdd)),
            tester.getRect(byId(SemanticsIds.categoryBarMenu)),
            tester.getRect(find.byType(PaneSearchField)),
          ];
          final room = tester.getRect(find.byType(AppBar));
          for (final (i, part) in bar.indexed) {
            expect(room.expandToInclude(part), room);
            if (i > 0) {
              expect(part.left, greaterThanOrEqualTo(bar[i - 1].right));
            }
          }
          expect(isWhole(tester, find.byType(ToolbarTitle)), isTrue);
          expect(
            tester.widget<ToolbarTitle>(find.byType(ToolbarTitle)).subtitle,
            isNotEmpty,
          );
          final first = service.categories.first.id;
          expect(tester.getSize(rowOf(first)).height, greaterThan(50));
          final colors = Theme.of(tester.element(rowOf(first))).colorScheme;
          expect(
            tester
                .widget<Scaffold>(
                  find.descendant(
                    of: find.byType(CalendarCategoriesPage),
                    matching: find.byType(Scaffold),
                  ),
                )
                .backgroundColor,
            colors.rowGroup,
          );
          expect(
            tester.widget<Icon>(handleOf(first)).color,
            colors.onSurfaceVariant,
          );

          // A row's second line may be cut, and is for the app's own in German
          // and Romanian; a name is none of those that end in an ellipsis.
          for (final category in service.categories) {
            await tester.scrollUntilVisible(
              rowOf(category.id),
              60,
              scrollable: find
                  .descendant(
                    of: find.byType(CustomScrollView),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
            final name = find.descendant(
              of: rowOf(category.id),
              matching: find.byType(CutTextTooltip),
            );
            expect(isWhole(tester, name.first), isTrue, reason: category.id);
          }

          for (final (id, items) in [
            (reading.id, 7),
            // Nothing takes a built-in away.
            (kFallbackCategoryId, 6),
          ]) {
            await tester.ensureVisible(rowOf(id));
            await tester.pumpAndSettle();
            await tester.tapAt(
              tester.getCenter(rowOf(id)),
              buttons: kSecondaryButton,
            );
            await tester.pumpAndSettle();
            final rows = find.byType(FormMenuItemRow);
            expect(rows, findsNWidgets(items));
            expect(isWhole(tester, rows), isTrue);
            for (var i = 0; i < items; i++) {
              await tester.ensureVisible(rows.at(i));
              await tester.pumpAndSettle();
              final window = Offset.zero & const Size(700, 480);
              expect(
                window.expandToInclude(tester.getRect(rows.at(i))),
                window,
              );
            }
            expect(tester.takeException(), isNull);
            await press(tester, LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
          }
        });
      }
    }

    testWidgets('puts an archived one under its heading, with its avatar at '
        'half strength and its words at full', (tester) async {
      await tester.runAsync(() => service.setHidden(garden.id, true));
      await pump(tester);
      final row = shellOf(garden.id);
      double opacityOf(Finder inRow) => tester
          .widgetList<Opacity>(
            find.ancestor(
              of: inRow,
              matching: find.descendant(
                of: row,
                matching: find.byType(Opacity),
              ),
            ),
          )
          .fold(1, (all, one) => all * one.opacity);

      expect(
        opacityOf(find.descendant(of: row, matching: find.byType(EventAvatar))),
        0.5,
      );
      expect(opacityOf(find.text('Garden')), 1);
      expect(
        tester.getTopLeft(row).dy,
        greaterThan(
          tester
              .getTopLeft(byId(SemanticsIds.categorySectionArchivedHeader))
              .dy,
        ),
      );
    });

    testWidgets('makes a category from the toolbar, whose row has the keys '
        'then', (tester) async {
      await pump(tester);
      await tester.tap(byId(SemanticsIds.categoryAdd));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.categoryEditorName),
          matching: find.byType(EditableText),
        ),
        'Swimming',
      );
      await tester.pump();
      await press(
        tester,
        LogicalKeyboardKey.enter,
        held: LogicalKeyboardKey.metaLeft,
      );
      await settle(tester);

      final made = service.categories.last;
      expect(made.name, 'Swimming');
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(ringed(tester), reading.id, reason: 'the one over the new one');
    });
  });

  group('by the keyboard alone', () {
    testWidgets('the arrows go from row to row, Return opens the form, and '
        'the keys are on the row again after it', (tester) async {
      await pump(tester);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(ringed(tester), order()[0]);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(ringed(tester), order()[1]);

      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.widget<CategoryEditorSheet>(form).initial!.id, order()[1]);
      expect(panelOf(tester, form), isNotNull);

      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(form, findsNothing);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(ringed(tester), order()[2]);
    });

    testWidgets('⌃↩ opens the menu of the row', (tester) async {
      await pump(tester);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(
        tester,
        LogicalKeyboardKey.enter,
        held: LogicalKeyboardKey.controlLeft,
      );
      await tester.pumpAndSettle();
      expect(byId(SemanticsIds.categoryMenuEdit), findsOneWidget);
      expect(ringed(tester), order().first);
    });

    testWidgets('⌘⌫ asks for the row that shows the keys, and for none of the '
        "app's own", (tester) async {
      await pump(tester);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(isOn(AppCommandId.delete), isFalse);
      await press(
        tester,
        LogicalKeyboardKey.backspace,
        held: LogicalKeyboardKey.metaLeft,
      );
      await settle(tester);
      expect(delete, findsNothing);

      await press(tester, LogicalKeyboardKey.end);
      await tester.pump();
      expect(ringed(tester), reading.id);
      expect(isOn(AppCommandId.delete), isTrue);
      await press(
        tester,
        LogicalKeyboardKey.backspace,
        held: LogicalKeyboardKey.metaLeft,
      );
      await settle(tester);
      expect(
        tester.widget<CategoryDeleteSheet>(delete).category.id,
        reading.id,
      );
      await tester.tap(byId(SemanticsIds.categoryDeleteConfirm));
      await settle(tester);
      expect(order(), isNot(contains(reading.id)));
      expect(delete, findsNothing);
    });

    testWidgets('File ▸ Rename… opens the form of the row that shows the keys, '
        "if it is the person's own and was made by them", (tester) async {
      final theirs = await addTheirs(tester);
      await pump(tester);
      expect(isOn(AppCommandId.rename), isFalse, reason: 'no row shows them');
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(ringed(tester), order().first);
      expect(isOn(AppCommandId.rename), isFalse, reason: "the app's own");
      await press(tester, LogicalKeyboardKey.end);
      await tester.pump();
      expect(ringed(tester), theirs);
      expect(isOn(AppCommandId.rename), isFalse, reason: "the partner's");

      await press(tester, LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(ringed(tester), reading.id);
      expect(isOn(AppCommandId.rename), isTrue);
      AppCommands.instance.invoke(AppCommandId.findInNote);
      await tester.pump();
      expect(isOn(AppCommandId.rename), isFalse, reason: 'in the field');

      await press(tester, LogicalKeyboardKey.escape);
      await press(tester, LogicalKeyboardKey.end);
      await press(tester, LogicalKeyboardKey.arrowUp);
      await tester.pump();
      AppCommands.instance.invoke(AppCommandId.rename);
      await tester.pumpAndSettle();
      expect(tester.widget<CategoryEditorSheet>(form).initial!.id, reading.id);
    });

    testWidgets("⌃↩ and ⌘⌫ do nothing on a partner's row", (tester) async {
      final theirs = await addTheirs(tester);
      await pump(tester);
      await press(tester, LogicalKeyboardKey.end);
      await tester.pump();
      expect(ringed(tester), theirs);
      expect(isOn(AppCommandId.delete), isFalse);
      for (final (key, held) in const [
        (LogicalKeyboardKey.enter, LogicalKeyboardKey.controlLeft),
        (LogicalKeyboardKey.backspace, LogicalKeyboardKey.metaLeft),
      ]) {
        await press(tester, key, held: held);
        await settle(tester);
        expect(find.byType(FormMenuItemRow), findsNothing);
        expect(find.byType(FormSheetHeader), findsNothing);
        expect(ringed(tester), theirs);
      }
    });

    for (final (sheet, open) in <(String, _Leave)>[
      ('the form', (tester) => press(tester, LogicalKeyboardKey.enter)),
      (
        'the delete',
        (tester) => press(
          tester,
          LogicalKeyboardKey.backspace,
          held: LogicalKeyboardKey.metaLeft,
        ),
      ),
      (
        "a partner's window",
        (tester) async {
          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.enter);
        },
      ),
    ]) {
      testWidgets('with $sheet open no command takes the keys from it', (
        tester,
      ) async {
        await addTheirs(tester);
        await pump(tester);
        await press(tester, LogicalKeyboardKey.end);
        await press(tester, LogicalKeyboardKey.arrowUp);
        await tester.pump();
        expect(ringed(tester), reading.id);
        await open(tester);
        await settle(tester);
        final sheets = find.byType(FormSheetHeader);
        expect(sheets, findsOneWidget);
        final keys = FocusManager.instance.primaryFocus;
        for (final id in [
          AppCommandId.findInNote,
          AppCommandId.rename,
          AppCommandId.delete,
        ]) {
          expect(isOn(id), isFalse, reason: '$id');
          AppCommands.instance.invoke(id);
          await settle(tester);
          expect(FocusManager.instance.primaryFocus, same(keys));
          expect(sheets, findsOneWidget);
        }
      });
    }

    testWidgets('pressed twice, a key opens one sheet', (tester) async {
      await pump(tester);
      await press(tester, LogicalKeyboardKey.end);
      await tester.pump();
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      }
      await settle(tester);
      expect(delete, findsOneWidget);
    });

    testWidgets('Delete chosen over a hidden window asks for nothing', (
      tester,
    ) async {
      await pump(tester);
      await press(tester, LogicalKeyboardKey.end);
      await tester.pump();
      final chosen = command(AppCommandId.delete)!;
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      chosen.invoke();
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(delete, findsNothing);
      expect(ringed(tester), reading.id);
    });
  });

  group('the search', () {
    testWidgets('has ⌘F, goes down to what it found, and gives the keys back '
        'by Escape once it is empty', (tester) async {
      await pump(tester);
      expect(isOn(AppCommandId.findInNote), isTrue);
      AppCommands.instance.invoke(AppCommandId.findInNote);
      await tester.pump();
      final field = tester.widget<EditableText>(searchText());
      expect(field.focusNode.hasFocus, isTrue);

      await tester.enterText(searchText(), 'gar');
      await tester.pump();
      expect(rowOf(garden.id), findsOneWidget);
      expect(rowOf(climbing.id), findsNothing);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(ringed(tester), garden.id);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(field.focusNode.hasFocus, isTrue, reason: 'over the first row');

      await press(tester, LogicalKeyboardKey.escape);
      expect(field.controller.text, isEmpty);
      expect(rowOf(climbing.id), findsOneWidget);
      expect(field.focusNode.hasFocus, isTrue);
      await press(tester, LogicalKeyboardKey.escape);
      expect(field.focusNode.hasFocus, isFalse);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(ringed(tester), isNotNull);
    });

    testWidgets('gives the keys to the list by Tab, on a row that was found', (
      tester,
    ) async {
      await pump(tester);
      AppCommands.instance.invoke(AppCommandId.findInNote);
      await tester.pump();
      await tester.enterText(searchText(), 'gar');
      await tester.pump();
      await press(tester, LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        tester.widget<EditableText>(searchText()).focusNode.hasFocus,
        isFalse,
      );
      expect(ringed(tester), garden.id);
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.widget<CategoryEditorSheet>(form).initial!.id, garden.id);
    });

    testWidgets('is called by what it searches', (tester) async {
      await pump(tester);
      expect(
        tester
            .getSemantics(byId(SemanticsIds.categorySearch))
            .getSemanticsData()
            .label,
        l10n.searchCategories,
      );
      expect(find.text(l10n.search), findsOneWidget);
    });

    testWidgets('locks the order where it stands: the handle is off and says '
        'why, and the menu has no step', (tester) async {
      await pump(tester);
      expect(
        find.ancestor(of: handleOf(garden.id), matching: find.byType(Tooltip)),
        findsNothing,
        reason: 'a tooltip would take the drag',
      );
      final at = tester.getTopLeft(find.byType(CustomScrollView));
      await tester.enterText(searchText(), 'gar');
      await tester.pump();
      expect(tester.getTopLeft(find.byType(CustomScrollView)), at);
      expect(find.byType(ReorderLockedHint), findsNothing);
      expect(
        tester
            .widget<Tooltip>(
              find.ancestor(
                of: handleOf(garden.id),
                matching: find.byType(Tooltip),
              ),
            )
            .message,
        l10n.categoryReorderLockedHint,
      );
      expect(
        tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: handleOf(garden.id),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity,
        0.38,
      );
      final before = order();
      await tester.drag(
        handleOf(garden.id),
        const Offset(0, 200),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(order(), before);

      await tester.tap(menuOf(garden.id));
      await tester.pumpAndSettle();
      for (final item in [
        SemanticsIds.categoryMenuMoveToTop,
        SemanticsIds.categoryMenuUp,
        SemanticsIds.categoryMenuDown,
      ]) {
        expect(isItemOn(tester, item), isFalse, reason: item);
      }
      expect(isItemOn(tester, SemanticsIds.categoryMenuEdit), isTrue);
    });

    testWidgets('that finds nothing says so under the same toolbar', (
      tester,
    ) async {
      await pump(tester);
      await tester.enterText(searchText(), 'zzz');
      await tester.pump();
      expect(
        tester.widget<ColumnEmptyState>(find.byType(ColumnEmptyState)).text,
        l10n.noCategoriesMatch,
      );
      expect(byId(SemanticsIds.categoryAdd), findsOneWidget);
      expect(byId(SemanticsIds.categorySearch), findsOneWidget);
    });
  });

  group('the order', () {
    testWidgets('moves by the handle at the end of the row', (tester) async {
      await pump(tester);
      expect(
        tester.getRect(handleOf(climbing.id)).left,
        greaterThan(tester.getRect(menuOf(climbing.id)).right),
      );
      final before = order();
      await dragDown(tester, climbing.id);
      await settle(tester);
      expect(
        order(),
        before
          ..remove(climbing.id)
          ..insert(before.length - 1, climbing.id),
      );
      expect(form, findsNothing, reason: 'nor has the press opened it');
    });

    testWidgets('moves a step by the menu, which is off at the ends', (
      tester,
    ) async {
      await pump(tester);
      final before = order();
      await tester.tap(menuOf(garden.id));
      await tester.pumpAndSettle();
      await choose(tester, SemanticsIds.categoryMenuUp);
      expect(order().indexOf(garden.id), before.indexOf(garden.id) - 1);
      await tester.tap(menuOf(garden.id));
      await tester.pumpAndSettle();
      await choose(tester, SemanticsIds.categoryMenuDown);
      expect(order(), before);

      await tester.tap(menuOf(reading.id));
      await tester.pumpAndSettle();
      expect(isItemOn(tester, SemanticsIds.categoryMenuDown), isFalse);
      expect(isItemOn(tester, SemanticsIds.categoryMenuUp), isTrue);
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(menuOf(before.first));
      await tester.pumpAndSettle();
      expect(isItemOn(tester, SemanticsIds.categoryMenuUp), isFalse);
      expect(isItemOn(tester, SemanticsIds.categoryMenuDown), isTrue);
    });

    testWidgets('keeps every step of three, the third made while the second '
        'is still on its way', (tester) async {
      await pump(tester);
      final before = order();
      final moved = before.first;
      var steps = 0;
      void stands() => expect(
        shownOrder(tester).indexOf(moved),
        steps,
        reason: 'no frame shows an order older than the last step',
      );

      Future<void> stepDown() async {
        await moveDownByKeys(tester, moved);
        steps++;
        await tester.pump();
        stands();
      }

      final first = hold();
      await stepDown();
      await stepDown();
      await drain(tester);
      final second = hold();
      first.complete();
      await drain(tester, each: stands);
      expect(order().indexOf(moved), 1, reason: 'the first is stored alone');
      await stepDown();
      second.complete();
      await drain(tester, each: stands);
      await settle(tester);
      stands();
      final now = before
        ..remove(moved)
        ..insert(3, moved);
      expect(order(), now);
      expect(await storedOrder(tester), now);
      expect(shownOrder(tester), now);
    });

    for (final isByKeys in [true, false]) {
      testWidgets('keeps a row in view that goes to the top from far down, by '
          '${isByKeys ? '⌃↩' : 'its ⋮'}', (tester) async {
        await pump(tester, surface: const Size(700, 480));
        final list = tester.getRect(find.byType(CustomScrollView));
        final last = order().last;
        await press(tester, LogicalKeyboardKey.end);
        await tester.pump();
        expect(shownOrder(tester), isNot(contains(order().first)));
        if (isByKeys) {
          await chooseByKeys(tester, last, SemanticsIds.categoryMenuMoveToTop);
        } else {
          await tester.tap(menuOf(last));
          await tester.pumpAndSettle();
          await tester.tap(byId(SemanticsIds.categoryMenuMoveToTop));
        }
        await settle(tester);
        expect(order().first, last);
        final row = tester.getRect(shellOf(last));
        expect(list.expandToInclude(row), list);
        expect(isOn(AppCommandId.delete), isByKeys);
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(ringed(tester), order()[1], reason: 'the keys are on it');
      });
    }

    testWidgets('numbers what a pull added meanwhile as well, so that no two '
        'have one place', (tester) async {
      await pump(tester);
      final moved = order().first;
      final first = hold();
      await moveDownByKeys(tester, moved);
      await moveDownByKeys(tester, moved);
      unawaited(
        db
            .into(db.calendarCategories)
            .insert(
              CalendarCategoriesCompanion.insert(
                id: 'pulled',
                name: 'Pilates',
                colorValue: 0xFF445566,
                iconKey: 'event',
                sortOrder: const Value(3),
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            ),
      );
      unawaited(service.reload());
      await drain(tester);
      final second = hold();
      first.complete();
      await drain(tester);
      expect(order(), contains('pulled'));
      expect(shownOrder(tester), isNot(contains('pulled')));
      await moveDownByKeys(tester, moved);
      second.complete();
      await settle(tester);

      final places = [
        for (final row in (await tester.runAsync(
          db.calendarCategoryDao.getAll,
        ))!)
          row.sortOrder,
      ]..sort();
      expect(places, [for (var i = 0; i < order().length; i++) i]);
      expect(order().indexOf(moved), 3);
      expect(order().last, 'pulled');
      expect(shownOrder(tester), order());
    });

    testWidgets('that the store refuses is taken back, and said', (
      tester,
    ) async {
      await pump(tester);
      final before = order();
      statements.refusesBatches = true;
      await moveDownByKeys(tester, before.first);
      await settle(tester);
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
      expect(shownOrder(tester), before);
      expect(await storedOrder(tester), before);

      statements.refusesBatches = false;
      await moveDownByKeys(tester, before.first);
      await settle(tester);
      expect(order().indexOf(before.first), 1, reason: 'the page goes on');
      expect(shownOrder(tester), order());
    });
  });

  group('the menu', () {
    List<String> shown(WidgetTester tester) => [
      for (final row in tester.widgetList<FormMenuItemRow>(
        find.byType(FormMenuItemRow),
      ))
        row.label,
    ];

    testWidgets('is the same on ⋮ and at a right-click, with Share while '
        'paired alone, and rings its row', (tester) async {
      await pump(tester);
      await tester.tap(menuOf(garden.id));
      await tester.pumpAndSettle();
      final onButton = shown(tester);
      expect(onButton, [
        l10n.moveToTop,
        l10n.categoryMoveUp,
        l10n.categoryMoveDown,
        l10n.edit,
        l10n.categoryArchive,
        l10n.categoryDeleteEllipsis,
      ]);
      expect(find.byType(PopupMenuDivider), findsOneWidget);
      expect(ringed(tester), garden.id);
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(ringed(tester), isNull);

      final at = tester.getCenter(rowOf(garden.id));
      await tester.tapAt(at, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(shown(tester), onButton);
      expect(ringed(tester), garden.id);
      expect(
        tester.getRect(byId(SemanticsIds.categoryMenuMoveToTop)).left,
        closeTo(at.dx, 24),
        reason: 'at the pointer',
      );
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      share.emit(const ShareReady(_maria));
      await settle(tester);
      await tester.tap(menuOf(garden.id));
      await tester.pumpAndSettle();
      expect(shown(tester), contains(l10n.shareWithPartner('Maria')));
      await choose(tester, SemanticsIds.categoryMenuShare);
      expect(share.categorySets, [
        {garden.id},
      ]);
    });

    testWidgets("leaves Delete… out on the app's own, and keeps what a row has "
        'but not now', (tester) async {
      await pump(tester);
      const moves = [
        SemanticsIds.categoryMenuMoveToTop,
        SemanticsIds.categoryMenuUp,
        SemanticsIds.categoryMenuDown,
      ];
      Future<List<bool>> movesOf(String id) async {
        await tester.ensureVisible(menuOf(id));
        await tester.pumpAndSettle();
        await tester.tap(menuOf(id));
        await tester.pumpAndSettle();
        final on = [for (final move in moves) isItemOn(tester, move)];
        final isOwn = order().indexOf(id) >= order().indexOf(climbing.id);
        expect(shown(tester), [
          l10n.moveToTop,
          l10n.categoryMoveUp,
          l10n.categoryMoveDown,
          l10n.edit,
          l10n.categoryArchive,
          if (isOwn) l10n.categoryDeleteEllipsis,
        ]);
        expect(
          find.byType(PopupMenuDivider),
          isOwn ? findsOneWidget : findsNothing,
        );
        await press(tester, LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        return on;
      }

      expect(await movesOf(order().first), [false, false, true]);
      expect(await movesOf(kFallbackCategoryId), [true, true, true]);
      expect(await movesOf(reading.id), [true, true, false]);
      await tester.enterText(searchText(), 'rea');
      await tester.pump();
      expect(await movesOf(reading.id), [false, false, false]);
    });
  });

  testWidgets("a partner's category has no handle and no menu, and a click "
      'opens its small window beside it', (tester) async {
    final theirs = await addTheirs(tester);
    await pump(tester);
    final row = byId(SemanticsIds.categoryPartnerRow(theirs));
    final shell = find.ancestor(
      of: row,
      matching: find.byType(ContentRowShell),
    );
    for (final icon in [Icons.drag_handle, Icons.more_vert_rounded]) {
      expect(
        find.descendant(of: shell, matching: find.byIcon(icon)),
        findsNothing,
      );
    }
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(row), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.byType(FormMenuItemRow), findsNothing);

    await tester.tap(shell);
    await settle(tester);
    final sheet = find.byType(SharedCategorySheet);
    expect(isPopover(tester, sheet), isTrue);
    await press(tester, LogicalKeyboardKey.escape);
    await settle(tester);
    expect(sheet, findsNothing);
  });

  group('the form', () {
    Future<void> openForm(WidgetTester tester) async {
      await pump(tester);
      await tester.tap(shellOf(garden.id));
      await tester.pumpAndSettle();
    }

    Future<void> openRow(WidgetTester tester, String id) async {
      await tester.ensureVisible(byId(id));
      await tester.pumpAndSettle();
      await tester.tap(byId(id));
      await tester.pumpAndSettle();
    }

    testWidgets('has its icon, its kind and its goal picked beside their '
        'rows, and stores nothing of it before Save', (tester) async {
      await openForm(tester);
      final writes = statements..reset();
      await openRow(tester, SemanticsIds.categoryEditorIcon);
      expect(isPopover(tester, find.byType(IconPickerSheet)), isTrue);
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      await openRow(tester, SemanticsIds.categoryEditorKind);
      expect(isPopover(tester, find.byType(CategoryKindSheet)), isTrue);
      final sport = byId(SemanticsIds.categoryKind('workout'));
      await tester.ensureVisible(sport);
      await tester.pumpAndSettle();
      await tester.tap(sport);
      await tester.pumpAndSettle();
      expect(find.byType(CategoryKindSheet), findsNothing);

      await openRow(tester, SemanticsIds.categoryEditorGoal);
      expect(isPopover(tester, find.byType(CategoryGoalSheet)), isTrue);
      expect(form, findsOneWidget);
      expect(
        writes
            .matching('calendar_categor')
            .where((sql) => !sql.startsWith('SELECT')),
        isEmpty,
      );
    });

    for (final (way, leave, keeps) in <(String, _Leave, bool)>[
      ('a click outside', _clickOutside, true),
      ('⌘↩', _primaryKey, true),
      ('Escape', _escape, false),
      ('✕', _closeGoal, false),
    ]) {
      testWidgets('${keeps ? 'keeps' : 'drops'} a goal that was left by $way', (
        tester,
      ) async {
        await openForm(tester);
        await openRow(tester, SemanticsIds.categoryEditorKind);
        final sport = byId(SemanticsIds.categoryKind('workout'));
        await tester.ensureVisible(sport);
        await tester.pumpAndSettle();
        await tester.tap(sport);
        await tester.pumpAndSettle();
        await openRow(tester, SemanticsIds.categoryEditorGoal);
        final gap = byId(SemanticsIds.categoryGoalType('maxGap'));
        await tester.tap(gap);
        await tester.pump();

        await leave(tester);
        await tester.pumpAndSettle();
        expect(find.byType(CategoryGoalSheet), findsNothing);
        expect(form, findsOneWidget);
        expect(
          find.descendant(
            of: byId(SemanticsIds.categoryEditorGoal),
            matching: find.text(l10n.categoryGoalNone),
          ),
          keeps ? findsNothing : findsOneWidget,
        );
      });
    }

    testWidgets('drops what was only looked for in its icon and its kind, left '
        'by a click outside', (tester) async {
      await openForm(tester);
      for (final (row, sheet) in [
        (SemanticsIds.categoryEditorIcon, find.byType(IconPickerSheet)),
        (SemanticsIds.categoryEditorKind, find.byType(CategoryKindSheet)),
      ]) {
        await openRow(tester, row);
        expect(isPopover(tester, sheet), isTrue);
        final field = find.descendant(
          of: sheet,
          matching: find.byType(EditableText),
        );
        if (field.evaluate().isNotEmpty) {
          await tester.enterText(field, 'gym');
          await tester.pump();
        }
        await _clickOutside(tester);
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        expect(form, findsOneWidget, reason: 'the small window alone goes');
      }
      // Nothing of it is a change: the form asks nothing.
      await _clickOutside(tester);
      await tester.pumpAndSettle();
      expect(form, findsNothing);
      expect(byId(SemanticsIds.unsavedDiscard), findsNothing);
      expect(CalendarCategories.byId(garden.id)!.iconKey, 'event');
      expect(CategoryProfiles.profileFor(garden.id), isNull);
    });

    testWidgets('keeps the kind that was picked when its window is opened '
        'again and left by a click outside', (tester) async {
      await openForm(tester);
      await pickKind(tester);
      await openRow(tester, SemanticsIds.categoryEditorKind);
      await _clickOutside(tester);
      await tester.pumpAndSettle();
      await _primaryKey(tester);
      await settle(tester);
      expect(
        CategoryProfiles.profileFor(garden.id)?.kind,
        CategoryKind.workout,
      );
    });

    testWidgets('has its ✕ do nothing while it saves', (tester) async {
      await openForm(tester);
      await name(tester, 'Orchard');
      final gate = hold();
      await _primaryKey(tester);
      await settle(tester);
      await tester.tap(
        byId(SemanticsIds.categoryEditorClose),
        warnIfMissed: false,
      );
      await settle(tester);
      expect(form, findsOneWidget);
      expect(byId(SemanticsIds.unsavedDiscard), findsNothing);
      gate.complete();
      await settle(tester);
      expect(form, findsNothing);
      expect(CalendarCategories.byId(garden.id)!.name, 'Orchard');
    });

    testWidgets('keeps no goal that was only looked at', (tester) async {
      await openForm(tester);
      await openRow(tester, SemanticsIds.categoryEditorKind);
      final sport = byId(SemanticsIds.categoryKind('workout'));
      await tester.ensureVisible(sport);
      await tester.pumpAndSettle();
      await tester.tap(sport);
      await tester.pumpAndSettle();
      await openRow(tester, SemanticsIds.categoryEditorGoal);
      await _clickOutside(tester);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: byId(SemanticsIds.categoryEditorGoal),
          matching: find.text(l10n.categoryGoalNone),
        ),
        findsOneWidget,
      );
    });

    testWidgets('cannot be left while it saves, by Escape, a click outside, '
        '✕, ⌘Q or a second Save', (tester) async {
      await openForm(tester);
      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.categoryEditorName),
          matching: find.byType(EditableText),
        ),
        'Orchard',
      );
      await tester.pump();
      final gate = hold();
      await _primaryKey(tester);
      await settle(tester);
      for (final leave in [_escape, _clickOutside, _primaryKey]) {
        await leave(tester);
        await settle(tester);
        expect(form, findsOneWidget);
      }
      await tester.tap(
        byId(SemanticsIds.categoryEditorClose),
        warnIfMissed: false,
      );
      final answers = quit();
      await settle(tester);
      expect(answers, [AppExitResponse.cancel]);
      expect(form, findsOneWidget);
      expect(
        service.categories.singleWhere((c) => c.id == garden.id).name,
        'Garden',
      );

      gate.complete();
      await settle(tester);
      expect(form, findsNothing);
      expect(
        service.categories.singleWhere((c) => c.id == garden.id).name,
        'Orchard',
      );
    });
  });

  group('the delete', () {
    Future<void> ask(WidgetTester tester) async {
      await addEvent(tester, garden.id);
      await pump(tester);
      await tester.tap(menuOf(garden.id));
      await tester.pumpAndSettle();
      await choose(tester, SemanticsIds.categoryMenuDelete);
    }

    Future<String> homeOfEvent(WidgetTester tester) async =>
        (await tester.runAsync(
          () => db
              .customSelect("SELECT category FROM calendar_events")
              .map((row) => row.read<String>('category'))
              .getSingle(),
        ))!;

    testWidgets('is a panel, has its target picked beside the row, and moves '
        'the events there', (tester) async {
      await ask(tester);
      expect(panelOf(tester, delete), isNotNull);
      await tester.tap(byId(SemanticsIds.categoryDeleteTarget));
      await tester.pumpAndSettle();
      final picker = find.byType(CategoryPickerSheet);
      expect(isPopover(tester, picker), isTrue);
      final target = find.descendant(
        of: picker,
        matching: find.text('Reading'),
      );
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.categoryDeleteConfirm));
      await settle(tester);
      expect(delete, findsNothing);
      expect(rowOf(garden.id), findsNothing);
      expect(await homeOfEvent(tester), reading.id);
    });

    testWidgets('has its target picker left by a click outside, and the target '
        'as it was', (tester) async {
      await ask(tester);
      final row = byId(SemanticsIds.categoryDeleteTarget);
      for (final picked in [null, 'Reading']) {
        await tester.tap(row);
        await tester.pumpAndSettle();
        final picker = find.byType(CategoryPickerSheet);
        if (picked != null) {
          final target = find.descendant(
            of: picker,
            matching: find.text(picked),
          );
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
          await tester.tap(row);
          await tester.pumpAndSettle();
        }
        await _clickOutside(tester);
        await tester.pumpAndSettle();
        expect(picker, findsNothing);
        expect(delete, findsOneWidget, reason: 'the small window alone goes');
        expect(
          find.descendant(of: row, matching: find.text(picked ?? 'Other')),
          findsOneWidget,
        );
      }
    });

    testWidgets('that writes shows it and is left by nothing: not by Escape, '
        'a click on the dim, ✕ or a second Delete; a quit waits for it', (
      tester,
    ) async {
      await ask(tester);
      final spinner = find.descendant(
        of: delete,
        matching: find.byType(CircularProgressIndicator),
      );
      expect(spinner, findsNothing);
      final button = tester.getRect(byId(SemanticsIds.categoryDeleteConfirm));
      final gate = hold();
      await tester.tap(byId(SemanticsIds.categoryDeleteConfirm));
      await settle(tester);
      expect(spinner, findsOneWidget);
      expect(
        tester.getRect(byId(SemanticsIds.categoryDeleteConfirm)),
        button,
        reason: 'nothing moves',
      );
      for (final leave in <_Leave>[
        _escape,
        _clickOutside,
        _primaryKey,
        (tester) => tester.tap(
          byId(SemanticsIds.categoryDeleteClose),
          warnIfMissed: false,
        ),
        (tester) => tester.tap(
          byId(SemanticsIds.categoryDeleteConfirm),
          warnIfMissed: false,
        ),
        (tester) async => AppCommands.instance.invoke(AppCommandId.delete),
      ]) {
        await leave(tester);
        await settle(tester);
        expect(delete, findsOneWidget);
      }
      expect(order(), contains(garden.id));
      final answers = quit();
      await settle(tester);
      expect(answers, isEmpty, reason: 'the write is out');
      expect(delete, findsOneWidget);

      gate.complete();
      await settle(tester);
      expect(answers, [AppExitResponse.exit]);
      expect(delete, findsNothing);
      expect(order(), isNot(contains(garden.id)));
      expect(await homeOfEvent(tester), isNot(garden.id));
    });

    testWidgets('that fails after the events were moved leaves them where '
        'they were, and can be tried again', (tester) async {
      await ask(tester);
      statements.onStatement = (sql, _) {
        if (sql.startsWith('UPDATE "calendar_categories"')) {
          throw StateError('the disk is full');
        }
        return null;
      };
      await tester.tap(byId(SemanticsIds.categoryDeleteConfirm));
      await settle(tester);
      expect(
        statements.captured.map((s) => s.sql),
        contains(startsWith('UPDATE calendar_events SET category')),
        reason: 'the move was written first',
      );
      expect(delete, findsOneWidget);
      expect(find.text(l10n.categoryChangeFailed), findsOneWidget);
      expect(await homeOfEvent(tester), garden.id);

      statements.onStatement = null;
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.categoryDeleteConfirm));
      await settle(tester);
      expect(delete, findsNothing);
      expect(order(), isNot(contains(garden.id)));
    });
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('the form, its pickers and the delete fit in a window of '
        '700 × 480 at twice the text in $locale', (tester) async {
      await addEvent(tester, garden.id);
      await pump(
        tester,
        surface: const Size(700, 480),
        locale: locale,
        textScale: 2,
      );
      Future<void> open(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      void fits(Finder sheet, {bool isTitleWhole = true}) {
        expect(tester.takeException(), isNull);
        final box = tester.getRect(sheet);
        expect(
          (Offset.zero & const Size(700, 480)).expandToInclude(box),
          Offset.zero & const Size(700, 480),
        );
        final header = find.descendant(
          of: sheet,
          matching: find.byType(FormSheetHeader),
        );
        if (isTitleWhole) expect(isWhole(tester, header), isTrue);
        final buttons = find.descendant(
          of: header,
          matching: find.byWidgetPredicate((part) => part is ButtonStyleButton),
        );
        expect(buttons, findsWidgets);
        for (var i = 0; i < buttons.evaluate().length; i++) {
          expect(box.expandToInclude(tester.getRect(buttons.at(i))), box);
        }
      }

      await press(tester, LogicalKeyboardKey.end);
      await press(tester, LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(ringed(tester), garden.id);
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      // Its title ends in an ellipsis in German and Romanian.
      fits(form, isTitleWhole: locale.languageCode == 'en');
      await open(byId(SemanticsIds.categoryEditorKind));
      fits(find.byType(CategoryKindSheet));
      await open(byId(SemanticsIds.categoryKind('workout')));
      expect(find.byType(CategoryKindSheet), findsNothing);
      await open(byId(SemanticsIds.categoryEditorGoal));
      fits(find.byType(CategoryGoalSheet));
      await _closeGoal(tester);
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      // The kind that was picked is a change: the form asks.
      await tester.tap(byId(SemanticsIds.unsavedDiscard));
      await tester.pumpAndSettle();
      expect(form, findsNothing);

      await press(tester, LogicalKeyboardKey.end);
      await press(tester, LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      await press(
        tester,
        LogicalKeyboardKey.backspace,
        held: LogicalKeyboardKey.metaLeft,
      );
      await settle(tester);
      fits(delete);
      await open(byId(SemanticsIds.categoryDeleteTarget));
      fits(find.byType(CategoryPickerSheet));
    });
  }

  group('a write of the page, which nothing on it shows, is waited for by a '
      'quit:', () {
    for (final (name, item) in const [
      ('a step', SemanticsIds.categoryMenuUp),
      ('Move to top', SemanticsIds.categoryMenuMoveToTop),
      ('Archive', SemanticsIds.categoryMenuArchive),
    ]) {
      testWidgets(name, (tester) async {
        await pump(tester);
        final before = order();
        final gate = hold();
        await tester.tap(menuOf(garden.id));
        await tester.pumpAndSettle();
        await choose(tester, item);
        final answers = quit();
        await settle(tester);
        expect(answers, isEmpty);
        expect(order(), before);

        gate.complete();
        await settle(tester);
        expect(answers, [AppExitResponse.exit]);
        final now = service.categories.singleWhere((c) => c.id == garden.id);
        expect(now.isHidden || !listEquals(order(), before), isTrue);
      });
    }

    testWidgets('Share', (tester) async {
      share.emit(const ShareReady(_maria));
      await pump(tester);
      final gate = share.hold = Completer<void>();
      await tester.tap(menuOf(garden.id));
      await tester.pumpAndSettle();
      await choose(tester, SemanticsIds.categoryMenuShare);
      final answers = quit();
      await settle(tester);
      expect(answers, isEmpty);
      gate.complete();
      await settle(tester);
      expect(answers, [AppExitResponse.exit]);
    });

    for (final (name, road) in <(String, _Leave)>[
      (
        'Restore',
        (tester) async {
          await tester.runAsync(() => service.setHidden(garden.id, true));
          await pump(tester);
          hold();
          await tester.ensureVisible(menuOf(garden.id));
          await tester.pumpAndSettle();
          await tester.tap(menuOf(garden.id));
          await tester.pumpAndSettle();
          await choose(tester, SemanticsIds.categoryMenuArchive);
        },
      ),
      (
        'Sort A–Z',
        (tester) async {
          await pump(tester);
          hold();
          await tester.tap(byId(SemanticsIds.categoryBarMenu));
          await tester.pumpAndSettle();
          await choose(tester, SemanticsIds.categorySortAz);
          await tester.tap(byId(SemanticsIds.sheetConfirm));
          await tester.pumpAndSettle();
        },
      ),
      (
        'the handle',
        (tester) async {
          await pump(tester);
          hold();
          await dragDown(tester, climbing.id);
        },
      ),
      (
        'the share after the form',
        (tester) async {
          share.emit(const ShareReady(_maria));
          await pump(tester);
          final gate = share.hold = Completer<void>();
          await tester.tap(shellOf(garden.id));
          await tester.pumpAndSettle();
          final row = byId(SemanticsIds.categoryEditorShare);
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          await tester.tap(row);
          await tester.pump();
          await _primaryKey(tester);
          await settle(tester);
          statements.gate = gate;
          expect(form, findsNothing);
          expect(share.categorySets, [
            {garden.id},
          ]);
        },
      ),
      (
        "a share's Undo",
        (tester) async {
          share
            ..emit(const ShareReady(_maria))
            ..nextChange = ShareChange(sharedCategories: [garden]);
          await pump(tester);
          await tester.tap(menuOf(garden.id));
          await tester.pumpAndSettle();
          await choose(tester, SemanticsIds.categoryMenuShare);
          statements.gate = share.hold = Completer<void>();
          await tester.tap(find.text(l10n.undo));
          await settle(tester);
          expect(share.undone, hasLength(1));
        },
      ),
    ]) {
      testWidgets(name, (tester) async {
        await road(tester);
        final gate = statements.gate!;
        final answers = quit();
        await settle(tester);
        expect(answers, isEmpty);
        gate.complete();
        await settle(tester);
        expect(answers, [AppExitResponse.exit]);
      });
    }

    testWidgets('a second step meanwhile, which lands after it', (
      tester,
    ) async {
      await pump(tester);
      final before = order();
      final gate = hold();
      for (var i = 0; i < 2; i++) {
        await tester.tap(menuOf(reading.id));
        await tester.pumpAndSettle();
        await choose(tester, SemanticsIds.categoryMenuUp);
      }
      final answers = quit();
      await settle(tester);
      expect(answers, isEmpty);
      gate.complete();
      await settle(tester);
      expect(answers, [AppExitResponse.exit]);
      expect(order().indexOf(reading.id), before.indexOf(reading.id) - 2);
    });
  });

  group('a write that outlasts the quit', () {
    for (final isGone in [false, true]) {
      testWidgets('${isGone ? 'a delete of a row that had gone' : 'a delete'} '
          "takes its own panel away, and not the quit's question over it", (
        tester,
      ) async {
        await pump(tester);
        await tester.tap(menuOf(garden.id));
        await tester.pumpAndSettle();
        await choose(tester, SemanticsIds.categoryMenuDelete);
        if (isGone) {
          await tester.runAsync(
            () => db.calendarCategoryDao.softDeleteById(garden.id),
          );
        }
        final gate = hold();
        await tester.tap(byId(SemanticsIds.categoryDeleteConfirm));
        await settle(tester);
        final answers = quit(asks: true);
        await tester.pump(AppConstants.unsavedWorkFlushLimit);
        await settle(tester);
        final question = find.text(l10n.quitUnsavedTitle);
        expect(question, findsOneWidget);

        gate.complete();
        await settle(tester);
        if (isGone) {
          unawaited(service.reload());
          await settle(tester);
          CalendarEventService.notifyExternalChange();
        }
        await settle(tester);
        expect(question, findsOneWidget, reason: "the person's to answer");
        expect(answers, isEmpty);
        expect(delete, findsNothing);
        expect(
          find.text(l10n.categoryDeleted),
          isGone ? findsNothing : findsOneWidget,
        );

        await tester.tap(byId(SemanticsIds.sheetCancel));
        await settle(tester);
        expect(answers, [AppExitResponse.cancel]);
        expect(question, findsNothing);
        expect(rowOf(garden.id), findsNothing);
        expect(rowOf(reading.id), findsOneWidget);
        await tester.tap(shellOf(reading.id));
        await tester.pumpAndSettle();
        expect(form, findsOneWidget, reason: 'no panel was left behind');
      });
    }

    testWidgets("a Save takes its own form away, and not the quit's question "
        'over it, and hands back what it stored', (tester) async {
      share.emit(const ShareReady(_maria));
      await pump(tester);
      final gate = hold();
      await tester.tap(menuOf(reading.id));
      await tester.pumpAndSettle();
      await choose(tester, SemanticsIds.categoryMenuUp);
      await tester.tap(shellOf(garden.id));
      await tester.pumpAndSettle();
      final handedBack = ModalRoute.of(tester.element(form))!.popped;
      final answers = quit(asks: true);
      await name(tester, 'Orchard');
      final shareRow = byId(SemanticsIds.categoryEditorShare);
      await tester.ensureVisible(shareRow);
      await tester.pumpAndSettle();
      await tester.tap(shareRow);
      await tester.pump();
      await _primaryKey(tester);
      await tester.pump(AppConstants.appExitFlushLimit);
      await settle(tester);
      final question = find.text(l10n.quitUnsavedTitle);
      expect(question, findsOneWidget);
      gate.complete();
      await settle(tester);
      expect(question, findsOneWidget);
      expect(answers, isEmpty);
      expect(form, findsNothing);
      expect(
        await handedBack,
        isA<CategoryEditorResult>()
            .having((result) => result.category.name, 'its name', 'Orchard')
            .having((result) => result.share, 'its share', isTrue),
      );
      expect(share.categorySets, [
        {garden.id},
      ]);
      await tester.tap(byId(SemanticsIds.sheetCancel));
      await settle(tester);
      expect(answers, [AppExitResponse.cancel]);
      expect(
        find.descendant(of: rowOf(garden.id), matching: find.text('Orchard')),
        findsOneWidget,
      );
    });
  });

  testWidgets('a Save begun while a quit already waits is waited for to its '
      'end', (tester) async {
    await pump(tester);
    final first = hold();
    await tester.tap(menuOf(reading.id));
    await tester.pumpAndSettle();
    await choose(tester, SemanticsIds.categoryMenuUp);
    await tester.tap(shellOf(garden.id));
    await tester.pumpAndSettle();
    final answers = quit();
    await name(tester, 'Orchard');
    await pickKind(tester);
    await _primaryKey(tester);
    await drain(tester);
    final second = hold();
    first.complete();
    await drain(tester);
    expect(answers, isEmpty, reason: 'the category is not written yet');
    second.complete();
    await settle(tester);
    expect(answers, [AppExitResponse.exit]);
    expect(CalendarCategories.byId(garden.id)!.name, 'Orchard');
    expect(CategoryProfiles.profileFor(garden.id)?.kind, CategoryKind.workout);
  });

  testWidgets('a Save that wrote its first part hands that back on ✕, and the '
      'list shows it', (tester) async {
    await pump(tester);
    await tester.tap(shellOf(garden.id));
    await tester.pumpAndSettle();
    final answer = ModalRoute.of(tester.element(form))!.popped;
    await name(tester, 'Orchard');
    await pickKind(tester);
    statements.onStatement = (sql, _) {
      if (!sql.startsWith('SELECT') &&
          sql.contains('calendar_category_profiles')) {
        throw StateError('the disk is full');
      }
      return null;
    };
    await _primaryKey(tester);
    await settle(tester);
    expect(form, findsOneWidget);
    await tester.tap(byId(SemanticsIds.categoryEditorClose));
    await tester.pumpAndSettle();
    await tester.tap(byId(SemanticsIds.unsavedDiscard));
    await settle(tester);
    expect(form, findsNothing);
    expect((await answer as CategoryEditorResult).category.name, 'Orchard');
    expect(
      find.descendant(of: rowOf(garden.id), matching: find.text('Orchard')),
      findsOneWidget,
    );
    expect(CategoryProfiles.profileFor(garden.id), isNull);
  });

  group(
    'one sheet at a time holds for the window of a partner\'s category',
    () {
      final window = find.byType(SharedCategorySheet);

      for (final isClosed in [false, true]) {
        testWidgets('that still reads what it shows: another sheet opens all '
            'the same, and the window then does not'
            '${isClosed ? ', even once that one has closed' : ''}', (
          tester,
        ) async {
          final theirs = await addTheirs(tester);
          await pump(tester);
          final read = share.overviewHold = Completer<void>();
          await press(tester, LogicalKeyboardKey.end);
          await press(tester, LogicalKeyboardKey.enter);
          await press(tester, LogicalKeyboardKey.arrowUp);
          await press(tester, LogicalKeyboardKey.enter);
          await settle(tester);
          expect(form, findsOneWidget);
          if (isClosed) {
            await press(tester, LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
          }
          share.overviewHold = null;
          read.complete();
          await settle(tester);
          expect(window, findsNothing);
          expect(form, isClosed ? findsNothing : findsOneWidget);

          if (!isClosed) {
            await press(tester, LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
          }
          await tester.tap(partnerRowOf(theirs));
          await settle(tester);
          expect(window, findsOneWidget);
        });
      }

      testWidgets('over a delete that still counts what it would move', (
        tester,
      ) async {
        final theirs = await addTheirs(tester);
        await pump(tester);
        await press(tester, LogicalKeyboardKey.end);
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(ringed(tester), reading.id);
        final read = Completer<void>();
        statements.onStatement = (_, _) => read.future;
        await press(
          tester,
          LogicalKeyboardKey.backspace,
          held: LogicalKeyboardKey.metaLeft,
        );
        await tester.tap(partnerRowOf(theirs));
        await settle(tester);
        expect(window, findsNothing);
        statements.onStatement = null;
        read.complete();
        await settle(tester);
        expect(delete, findsOneWidget);
        expect(window, findsNothing);
      });
    },
  );

  testWidgets("what was last tapped in a partner's window is waited for by a "
      'quit', (tester) async {
    SharedCategorySheet.reconcile = (_) async {};
    addTearDown(
      () => SharedCategorySheet.reconcile = AlertScheduler.reconcileAllQuietly,
    );
    final theirs = await addTheirs(tester);
    share.shareAlerts = ShareAlerts.category;
    await tester.runAsync(
      () => alerts.replaceForCategory(theirs, [
        for (final id in ['a1', 'a2'])
          CategoryAlert(
            id: id,
            categoryId: theirs,
            mode: AlertMode.notify,
            offsetMinutes: id == 'a1' ? 10 : 20,
            daysBefore: 1,
            dayMinute: 9 * 60,
          ),
      ]),
    );
    await pump(tester);
    await press(tester, LogicalKeyboardKey.end);
    await press(tester, LogicalKeyboardKey.enter);
    await settle(tester);

    final gate = hold();
    for (final index in [0, 1]) {
      await tester.tap(byId(SemanticsIds.sharedCategoryAlertSwitch(index)));
      await tester.pump();
    }
    var answers = quit();
    await settle(tester);
    expect(answers, isEmpty);
    gate.complete();
    await settle(tester);
    expect(answers, [AppExitResponse.exit]);
    expect(
      [
        for (final alert in EventAlerts.categoryAlertsFor(theirs))
          alert.enabled,
      ],
      [false, false],
    );

    // The quit has settled the small window, and was not the app's end here.
    await tester.tap(partnerRowOf(theirs));
    await settle(tester);
    final shown = share.settingsHold = Completer<void>();
    await tester.tap(byId(SemanticsIds.sharedCategorySheetShow));
    await tester.pump();
    answers = quit();
    await settle(tester);
    expect(answers, isEmpty);
    shown.complete();
    await settle(tester);
    expect(answers, [AppExitResponse.exit]);
    expect(share.shownSets, [(theirs, false)]);
  });

  testWidgets("a click outside a partner's window takes it away, and keeps "
      'what was switched in it', (tester) async {
    final theirs = await addTheirs(tester);
    await pump(tester);
    for (final isSwitched in [false, true]) {
      await tester.tap(partnerRowOf(theirs));
      await settle(tester);
      final window = find.byType(SharedCategorySheet);
      expect(isPopover(tester, window), isTrue);
      if (isSwitched) {
        await tester.tap(byId(SemanticsIds.sharedCategorySheetShow));
        await tester.pump();
      }
      await _clickOutside(tester);
      await settle(tester);
      expect(window, findsNothing);
      expect(share.shownSets, [if (isSwitched) (theirs, false)]);
    }
  });

  testWidgets("a quit does not wait for the alert pass after a partner's "
      'switch, which is stored before it', (tester) async {
    final theirs = await addTheirs(tester);
    await pump(tester);
    await press(tester, LogicalKeyboardKey.end);
    await press(tester, LogicalKeyboardKey.enter);
    await settle(tester);
    final store = share.settingsHold = Completer<void>();
    final pass = share.alertPassHold = Completer<void>();
    await tester.tap(byId(SemanticsIds.sharedCategorySheetShow));
    await tester.pump();
    final answers = quit();
    await settle(tester);
    expect(answers, isEmpty, reason: 'nothing is stored yet');
    store.complete();
    await settle(tester);
    expect(share.shownSets, [(theirs, false)]);
    expect(answers, [AppExitResponse.exit]);
    pass.complete();
    await settle(tester);
  });

  group('the small window of a goal', () {
    const sevenAndAHalf = ReportTarget(
      kind: TargetKind.atLeast,
      value: 450,
      period: TargetPeriod.week,
    );

    /// The window over [initial], and what it answers.
    Future<List<CategoryGoalResult?>> openGoal(
      WidgetTester tester, {
      ReportTarget? initial = sevenAndAHalf,
      ReportMeasure primary = ReportMeasure.hours,
      List<TargetPreset> presets = const [],
    }) async {
      await pump(tester);
      final row = tester.element(shellOf(garden.id));
      final answers = <CategoryGoalResult?>[];
      unawaited(
        CategoryGoalSheet.show(
          row,
          anchor: row,
          initial: initial,
          primary: primary,
          presets: presets,
        ).then(answers.add),
      );
      await tester.pumpAndSettle();
      return answers;
    }

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(
        find.descendant(
          of: byId(SemanticsIds.categoryGoalValue),
          matching: find.byType(EditableText),
        ),
        text,
      );
      await tester.pump();
    }

    Future<void> look(WidgetTester tester, List<TargetKind> kinds) async {
      for (final kind in kinds) {
        await tester.tap(byId(SemanticsIds.categoryGoalType(kind.name)));
        await tester.pump();
      }
    }

    /// What a click outside answers.
    Future<CategoryGoalResult?> left(
      WidgetTester tester,
      List<CategoryGoalResult?> answers,
    ) async {
      await _clickOutside(tester);
      await tester.pumpAndSettle();
      return answers.single;
    }

    Matcher saves(int value) => isA<CategoryGoalSaved>().having(
      (saved) => saved.target.value,
      'the value',
      value,
    );

    testWidgets('keeps the 7 h that were typed over a stored 7.5 h, which the '
        'field shows as 7', (tester) async {
      final answers = await openGoal(tester);
      await type(tester, '8');
      await type(tester, '7');
      expect(await left(tester, answers), saves(420));
    });

    testWidgets('keeps the 7 h that were typed under another type, back at '
        'the stored one', (tester) async {
      final answers = await openGoal(tester);
      await look(tester, [TargetKind.atMost]);
      await type(tester, '8');
      await type(tester, '7');
      await look(tester, [TargetKind.atLeast]);
      expect(await left(tester, answers), saves(420));
    });

    testWidgets('keeps another type as it says it, in whole hours', (
      tester,
    ) async {
      final answers = await openGoal(tester);
      await look(tester, [TargetKind.atMost]);
      expect(await left(tester, answers), saves(420));
    });

    testWidgets('stores nothing of a goal only looked at', (tester) async {
      final answers = await openGoal(tester);
      expect(await left(tester, answers), isNull);
    });

    testWidgets('stores nothing once the stored type is come back to, and says '
        'the stored value again', (tester) async {
      final answers = await openGoal(tester);
      final says = find.textContaining('7.5');
      expect(says, findsOneWidget);
      await look(tester, [TargetKind.maxGap, TargetKind.atMost]);
      expect(says, findsNothing);
      await look(tester, [TargetKind.atLeast]);
      expect(says, findsOneWidget);
      expect(await left(tester, answers), isNull);
    });

    testWidgets('stores nothing after a look at Budget, which shows a month', (
      tester,
    ) async {
      final answers = await openGoal(
        tester,
        initial: const ReportTarget(
          kind: TargetKind.atLeast,
          value: 750,
          period: TargetPeriod.week,
        ),
        primary: ReportMeasure.money,
      );
      await look(tester, [TargetKind.budget, TargetKind.atLeast]);
      expect(await left(tester, answers), isNull);
    });

    testWidgets('makes no goal of a look at another type and back', (
      tester,
    ) async {
      final answers = await openGoal(
        tester,
        initial: null,
        primary: ReportMeasure.money,
        presets: const [TargetPreset(TargetKind.atLeast, TargetPeriod.week)],
      );
      await look(tester, [TargetKind.budget, TargetKind.atLeast]);
      expect(await left(tester, answers), isNull);
    });

    for (final text in ['', '0']) {
      for (final (way, leave) in <(String, _Leave)>[
        ('a click outside', _clickOutside),
        ('Escape', _escape),
        ('⌘Q', (_) async => quit()),
      ]) {
        testWidgets('with ${text.isEmpty ? 'no number' : 'a 0'} in it is left '
            'by $way, and stores nothing', (tester) async {
          final answers = await openGoal(tester);
          await type(tester, text);
          await leave(tester);
          await settle(tester);
          expect(tester.takeException(), isNull);
          expect(answers, [null]);
        });
      }
    }
  });
}

/// The store of a case, which ends no write while there is a [gate].
class _Store extends StatementCounter {
  Completer<void>? gate;

  /// Whether a new order, the page's one batch, is refused.
  bool refusesBatches = false;

  @override
  Future<void> runBatched(QueryExecutor executor, BatchedStatements batch) =>
      refusesBatches
      ? Future.error(StateError('the disk is full'))
      : super.runBatched(executor, batch);

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    await gate?.future;
    return super.commitTransaction(inner);
  }
}

/// A share service whose [overview] can be held.
class _Share extends FakeShareService {
  Completer<void>? overviewHold;

  @override
  Future<ShareOverview> overview({bool withCounts = false}) async {
    await overviewHold?.future;
    return super.overview(withCounts: withCounts);
  }
}

typedef _Leave = Future<void> Function(WidgetTester tester);

Future<void> _escape(WidgetTester tester) =>
    tester.sendKeyEvent(LogicalKeyboardKey.escape);

Future<void> _clickOutside(WidgetTester tester) =>
    tester.tapAt(const Offset(1260, 780));

Future<void> _primaryKey(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
}

Future<void> _closeGoal(WidgetTester tester) =>
    tester.tap(find.bySemanticsIdentifier(SemanticsIds.categoryGoalClose));
