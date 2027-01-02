import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/bloc/share/share_bloc.dart';
import 'package:anta/constants/app_constants.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_icons.dart';
import 'package:anta/constants/calendar_palette.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/event_template.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/share_overview.dart';
import 'package:anta/services/calendar_palette_service.dart';
import 'package:anta/services/filter_preset_service.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/event_template_service.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/widgets/category_picker_sheet.dart';
import 'package:anta/widgets/color_palette_sheet.dart';
import 'package:anta/widgets/color_picker_sheet.dart';
import 'package:anta/widgets/color_swatch_picker.dart';
import 'package:anta/widgets/event_look_sheet.dart';
import 'package:anta/widgets/event_repeat_sheet.dart';
import 'package:anta/widgets/event_template_editor_sheet.dart';
import 'package:anta/widgets/filter_check_list_sheet.dart';
import 'package:anta/widgets/filter_preset_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/icon_picker_sheet.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/second_click_area.dart';
import 'package:anta/widgets/shared_categories_sheet.dart';
import 'package:anta/widgets/shared_category_sheet.dart';
import 'package:anta/widgets/time_pad_sheet.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/fake_share_service.dart';
import '../support/mac_layout_variant.dart';
import 'support/category_editor_robot.dart';
import 'support/layout_errors.dart';
import 'support/text_cuts.dart';

/// The calendar's sub-sheets on the Mac as what opens them has them: a small
/// window beside their row or a step of the one it is in, and what a click
/// outside keeps of both (`docs/macos-calendar-forms.md`, slice 5).
///
/// In the phone's own font, which stands in for the system's.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const mac = MacLayoutVariant();
  const smallMac = MacLayoutVariant(surface: Size(700, 480));

  /// Where no card of these cases reaches.
  const outside = Offset(1200, 700);
  const rowWidth = 300.0;

  late Directory tempDir;
  late AppDatabase db;
  late FilterPresetService presets;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
    tempDir = await Directory.systemTemp.createTemp('anta_mac_openers');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    CalendarPaletteService.reset();
    SettingsService.reset();
    FilterPresetService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    await CalendarPaletteService.getInstance();
    presets = await FilterPresetService.forTesting(db);
    CalendarCategories.updateCache([
      for (final (i, seed) in CalendarCategories.builtInSeeds.indexed)
        CalendarCategory(
          id: seed.id,
          name: seed.id,
          colorValue: seed.colorValue,
          iconKey: seed.iconKey,
          sortOrder: i,
          isBuiltIn: true,
        ),
    ]);
  });

  tearDown(() async {
    CalendarCategories.updateCache(const []);
    CalendarPaletteService.reset();
    FilterPresetService.reset();
    SettingsService.reset();
    await db.close();
  });

  Finder byId(String id) => find.bySemanticsIdentifier(id);
  Finder carrier(String id) => find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.identifier == id,
  );
  final popover = carrier(SemanticsIds.popover);
  final panel = carrier(SemanticsIds.panel);

  /// A page with one row, whose tap shows what [show] does for it.
  Future<_Opened<T>> open<T>(
    WidgetTester tester,
    Future<T?> Function(BuildContext context, BuildContext anchor) show, {
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isDark = false,
  }) async {
    final opened = _Opened<T>();
    await tester.pumpWidget(
      MaterialApp(
        theme: isDark ? AppTheme.dark() : AppTheme.light(),
        navigatorObservers: [SecondClickArea.routes],
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => SecondClickArea(
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: zoom,
            maxScaleFactor: zoom,
            child: child!,
          ),
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: SizedBox(
                width: rowWidth,
                child: FormActionRow(
                  glyph: Icons.add_rounded,
                  label: 'open',
                  onOpen: (anchor) async {
                    opened.answers.add(await show(anchor, anchor));
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    return opened;
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  Future<void> clickOutside(WidgetTester tester) async {
    await tester.tapAt(outside, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  Future<void> escape(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  }

  Future<_Opened<EventLookDraft>> openLook(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isDark = false,
  }) => open(
    tester,
    (context, anchor) => EventLookSheet.show(
      context,
      anchor: anchor,
      draft: const EventLookDraft(),
      category: CalendarCategories.resolve('gym'),
    ),
    locale: locale,
    zoom: zoom,
    isDark: isDark,
  );

  const weekly = EventRepeatDraft(
    recurring: true,
    kind: RepeatKind.weekly,
    interval: 1,
    weekdays: {DateTime.friday},
  );

  Future<_Opened<EventRepeatDraft>> openRepeat(WidgetTester tester) => open(
    tester,
    (context, anchor) => EventRepeatSheet.show(
      context,
      anchor: anchor,
      draft: weekly,
      startDate: DateTime.utc(2026, 9, 25),
      appearance: const CalendarAppearance(),
    ),
  );

  Future<_Opened<CalendarGridFilters>> openFilter(
    WidgetTester tester, {
    CalendarGridFilters filters = CalendarGridFilters.none,
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool isDark = false,
  }) => open(
    tester,
    (context, anchor) => CalendarFilterSheet.show(
      context,
      anchor: anchor,
      side: FormPopoverSide.below,
      filters: filters,
    ),
    locale: locale,
    zoom: zoom,
    isDark: isDark,
  );

  /// A colour the palette has, so choosing it adds none.
  final palettes = CalendarPalette.all.last;

  final hex = find.descendant(
    of: find.byType(ColorPickerSheet),
    matching: find.byType(TextField),
  );

  Future<void> pickColor(WidgetTester tester, [int? color]) async {
    await tap(tester, byId(SemanticsIds.swatchAdd));
    await tester.enterText(hex, CalendarPalette.hexOf(color ?? palettes));
    await tester.pumpAndSettle();
  }

  Future<void> pickIcon(WidgetTester tester) async {
    await tap(tester, byId(SemanticsIds.lookIcon));
    expect(find.byType(IconPickerSheet), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(IconPickerSheet),
        matching: find.byType(TextField),
      ),
      'cake',
    );
    await tester.pumpAndSettle();
    await tap(tester, find.byIcon(CalendarIcons.forKey('cake')!));
  }

  /// That one window is there, in the place of its opener and no panel over it.
  void expectStep<T extends Widget>() {
    expect(popover, findsOneWidget);
    expect(panel, findsNothing);
    expect(find.byType(T), findsOneWidget);
    expect(
      find.descendant(
        of: popover,
        matching: find.byIcon(Icons.arrow_back_rounded),
      ),
      findsOneWidget,
    );
  }

  /// That all of it stands in a window of 700 x 480.
  void expectInside(WidgetTester tester) {
    const window = Rect.fromLTWH(0, 0, 700, 480);
    final place = tester.getRect(popover);
    expect(place.expandToInclude(window), window);
  }

  /// That the control [at] has the keys.
  void expectKeysOn(WidgetTester tester, Finder at) => expect(
    find.descendant(
      of: at,
      matching: find.byElementPredicate(
        (e) => e == FocusManager.instance.primaryFocus?.context,
      ),
    ),
    findsOneWidget,
  );

  group('each stands beside its row, as wide as all', () {
    final shows =
        <String, Future<Object?> Function(BuildContext, BuildContext)>{
          'look': (context, anchor) => EventLookSheet.show(
            context,
            anchor: anchor,
            draft: const EventLookDraft(),
            category: CalendarCategories.resolve('gym'),
          ),
          'repeat': (context, anchor) => EventRepeatSheet.show(
            context,
            anchor: anchor,
            draft: weekly,
            startDate: DateTime.utc(2026, 9, 25),
            appearance: const CalendarAppearance(),
          ),
          'filter': (context, anchor) => CalendarFilterSheet.show(
            context,
            anchor: anchor,
            filters: CalendarGridFilters.none,
          ),
          'check list': (context, anchor) => FilterCheckListSheet.show(
            context,
            anchor: anchor,
            title: 'List',
            items: const [
              FilterCheckItem(id: 'a', icon: Icons.add, label: 'A'),
            ],
            selected: const {},
          ),
          'saved filters': (context, anchor) => FilterPresetSheet.show(
            context,
            anchor: anchor,
            current: CalendarGridFilters.none,
          ),
          'category': (context, anchor) => CategoryPickerSheet.pickSingle(
            context,
            anchor: anchor,
            selectedId: 'gym',
          ),
          'categories': (context, anchor) => CategoryPickerSheet.pickMulti(
            context,
            anchor: anchor,
            selected: const {'gym'},
          ),
          'icon': (context, anchor) =>
              IconPickerSheet.show(context, anchor: anchor, tint: Colors.red),
          'colour': (context, anchor) =>
              ColorPickerSheet.show(context, anchor: anchor),
        };
    for (final MapEntry(key: name, value: show) in shows.entries) {
      testWidgets(name, (tester) async {
        final opened = await open(tester, show);
        final row = tester.getRect(find.byType(FormActionRow).first);
        final place = tester.getRect(popover);
        expect(panel, findsNothing);
        expect(place.width, ShellMetrics.popoverWidth);
        expect(
          place.left,
          moreOrLessEquals(row.right + ShellMetrics.popoverGap, epsilon: 0.51),
        );
        // Untouched, a click outside answers nothing.
        await clickOutside(tester);
        expect(popover, findsNothing);
        expect(opened.answers, [null]);
      }, variant: mac);

      for (final (locale, zoom) in const [
        (Locale('en'), 1.0),
        (Locale('de'), 2.0),
      ]) {
        testWidgets('$name at 700 x 480 in ${locale.languageCode} at a zoom of '
            '$zoom', (tester) async {
          await tester.runAsync(
            () => presets.create(
              name: 'Tracked',
              filters: const CalendarGridFilters(trackedOnly: true),
            ),
          );
          final errors = await layoutErrorsDuring(
            () => open(tester, show, locale: locale, zoom: zoom),
          );
          expect(errors, isEmpty);
          expectInside(tester);
        }, variant: smallMac);
      }
    }
  });

  group('the look', () {
    testWidgets('a click outside keeps its icon, picked in the step', (
      tester,
    ) async {
      final opened = await openLook(tester);
      await pickIcon(tester);
      expect(find.byType(IconPickerSheet), findsNothing);
      expect(popover, findsOneWidget);
      await clickOutside(tester);
      expect(opened.answers, [const EventLookDraft(iconKey: 'cake')]);
    }, variant: mac);

    testWidgets('a click outside its colour keeps both', (tester) async {
      final opened = await openLook(tester);
      await pickIcon(tester);
      await pickColor(tester);
      expectStep<ColorPickerSheet>();
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(opened.answers, [
        EventLookDraft(iconKey: 'cake', colorValue: palettes),
      ]);
    }, variant: mac);

    testWidgets('Escape drops the colour and then the look', (tester) async {
      final opened = await openLook(tester);
      await pickIcon(tester);
      await pickColor(tester);
      await escape(tester);
      expect(find.byType(ColorPickerSheet), findsNothing);
      expect(find.byType(EventLookSheet), findsOneWidget);
      expect(opened.answers, isEmpty);
      await escape(tester);
      expect(opened.answers, [null]);
    }, variant: mac);

    testWidgets('a colour opened and left as it was is not chosen', (
      tester,
    ) async {
      final opened = await openLook(tester);
      await tap(tester, byId(SemanticsIds.swatchAdd));
      await clickOutside(tester);
      expect(opened.answers, [null]);
    }, variant: mac);

    testWidgets('but the same one typed is', (tester) async {
      final opened = await openLook(tester);
      await tap(tester, byId(SemanticsIds.swatchAdd));
      final text = tester.widget<TextField>(hex).controller!.text;
      await tester.enterText(hex, text.substring(0, 3));
      await tester.enterText(hex, text);
      await tester.pumpAndSettle();
      await clickOutside(tester);
      expect(CalendarPalette.hexOf(opened.answers.single!.colorValue!), text);
    }, variant: mac);

    for (final isSelected in [false, true]) {
      testWidgets('${isSelected ? 'Select puts' : 'a click outside keeps'} a '
          'new colour ${isSelected ? 'into the palette too' : 'for the event '
                    'alone'}', (tester) async {
        const own = 0xFF123456;
        final opened = await openLook(tester);
        await pickColor(tester, own);
        if (isSelected) {
          await tap(tester, byId(SemanticsIds.colorPickerSelect));
        }
        await clickOutside(tester);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        expect(opened.answers, [const EventLookDraft(colorValue: own)]);
        expect(CalendarPalette.contains(own), isSelected);
      }, variant: mac);
    }

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      for (final zoom in const [1.0, 1.15, 1.34, 2.0]) {
        testWidgets('in ${locale.languageCode} at a zoom of $zoom the title of '
            'its colour and the action are whole', (tester) async {
          final l10n = lookupAppLocalizations(locale);
          final errors = await layoutErrorsDuring(() async {
            await openLook(tester, locale: locale, zoom: zoom);
            await tap(tester, byId(SemanticsIds.swatchAdd));
          });
          expect(errors, isEmpty);
          final header = find.descendant(
            of: find.byType(ColorPickerSheet),
            matching: find.byType(FormSheetHeader),
          );
          final place = tester.getRect(popover);
          for (final words in [l10n.eventColorCustomTitle, l10n.select]) {
            final text = find.descendant(
              of: header,
              matching: find.text(words),
            );
            expect(tester.getRect(text).left, greaterThan(place.left));
            expect(tester.getRect(text).right, lessThan(place.right));
          }
          expect(textCuts(tester, header), isEmpty);
        }, variant: mac);
      }
    }
  });

  group('the palette', () {
    const own = 0xFF123456;
    const other = 0xFF654321;

    Future<void> openPalette(
      WidgetTester tester, {
      Locale locale = const Locale('en'),
      double zoom = 1,
    }) async {
      await tester.runAsync(() async {
        await (await CalendarPaletteService.getInstance()).add(own);
      });
      await openLook(tester, locale: locale, zoom: zoom);
      await tap(tester, byId(SemanticsIds.swatchManage));
    }

    /// The palette's own panel, which the appearance page opens.
    Future<void> openPanel(WidgetTester tester) async {
      await tester.runAsync(() async {
        await (await CalendarPaletteService.getInstance()).add(own);
      });
      await open(tester, (context, _) => ColorPaletteSheet.show(context));
    }

    Future<List<int>> custom(WidgetTester tester) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
      return CalendarPalette.custom;
    }

    Future<void> type(WidgetTester tester, int color) async {
      await tester.enterText(hex, CalendarPalette.hexOf(color));
      await tester.pumpAndSettle();
    }

    final ownRow = SemanticsIds.paletteRow(CalendarPalette.hexOf(own));

    testWidgets('is a step of the look, and gives the keys back to its dot', (
      tester,
    ) async {
      await openPalette(tester);
      expectStep<ColorPaletteSheet>();
      await tap(tester, byId(SemanticsIds.paletteAdd));
      expectStep<ColorPickerSheet>();
      await escape(tester);
      expectStep<ColorPaletteSheet>();
      expectKeysOn(tester, carrier(SemanticsIds.paletteAdd));
      await escape(tester);
      expect(find.byType(EventLookSheet), findsOneWidget);
      expectKeysOn(
        tester,
        find.byWidgetPredicate(
          (w) =>
              w is ColorSwatchDot && w.identifier == SemanticsIds.swatchManage,
        ),
      );
    }, variant: mac);

    for (final (place, show) in [
      ('as a step of the look', openPalette),
      ('in its own panel', openPanel),
    ]) {
      for (final (way, leave, isTyped, isKept)
          in <(String, Future<void> Function(WidgetTester), bool, bool)>[
            (
              'Select',
              (tester) => tap(tester, byId(SemanticsIds.colorPickerSelect)),
              true,
              true,
            ),
            ('a click outside', clickOutside, true, true),
            (
              'a quit',
              (tester) async {
                final answers = <bool>[];
                unawaited(QuitGuard.instance.mayQuit().then(answers.add));
                await tester.pumpAndSettle();
                expect(answers, [true]);
              },
              true,
              true,
            ),
            ('a click outside of an untouched one', clickOutside, false, false),
            ('Escape', escape, true, false),
            (
              'the button at its start',
              (tester) => tap(tester, byId(SemanticsIds.colorPickerClose)),
              true,
              false,
            ),
          ]) {
        testWidgets('$place ${isKept ? 'writes' : 'leaves out'} a colour added '
            'and one changed, at $way', (tester) async {
          await show(tester);
          await tap(tester, byId(SemanticsIds.paletteAdd));
          if (isTyped) await type(tester, other);
          await leave(tester);
          expect(await custom(tester), [own, if (isKept) other]);

          if (find.byType(ColorPaletteSheet).evaluate().isEmpty) {
            await tap(tester, find.text('open'));
            await tap(tester, byId(SemanticsIds.swatchManage));
          }
          await tap(tester, byId(ownRow));
          if (isTyped) await type(tester, 0xFF224466);
          await leave(tester);
          expect(await custom(tester), [
            isKept ? 0xFF224466 : own,
            if (isKept) other,
          ]);
        }, variant: mac);
      }

      for (final isFull in [true, false]) {
        testWidgets('$place says that it ${isFull ? 'is full' : 'has a colour'}'
            ', which a click outside would add', (tester) async {
          await show(tester);
          await tap(tester, byId(SemanticsIds.paletteAdd));
          await type(tester, isFull ? other : own);
          if (isFull) {
            // From elsewhere, for a full one opens no colour to add.
            await tester.runAsync(() async {
              final service = await CalendarPaletteService.getInstance();
              for (var i = 1; i < SettingsKeys.maxCustomCalendarColors; i++) {
                await service.add(0xFF000100 + i);
              }
            });
          }
          final before = CalendarPalette.custom;
          await clickOutside(tester);
          expect(await custom(tester), before);
          final l10n = lookupAppLocalizations(const Locale('en'));
          expect(
            find.text(
              isFull ? l10n.colorPaletteFull : l10n.colorAlreadyInPalette,
            ),
            findsOneWidget,
          );
          OverlaySnackbar.hide();
          await tester.pumpAndSettle();
        }, variant: mac);
      }

      testWidgets('$place has a quit wait until the colour it took is '
          'stored', (tester) async {
        final unsaved = UnsavedWorkRegistry();
        GetIt.I.registerSingleton<UnsavedWorkRegistry>(unsaved);
        addTearDown(() => GetIt.I.unregister<UnsavedWorkRegistry>());
        await show(tester);
        await tap(tester, byId(SemanticsIds.paletteAdd));
        await type(tester, other);
        late Completer<void> gate;
        late Future<void> held;
        await tester.runAsync(() async {
          gate = Completer<void>();
          held = db.transaction(() => gate.future);
          await Future<void>.delayed(const Duration(milliseconds: 2));
        });
        // A case that fails would wait for the store for ever as it closes.
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });
        var isFlushed = false;
        unawaited(
          QuitGuard.instance
              .mayQuit()
              .then((_) => unsaved.flushAll())
              .then((_) => isFlushed = true),
        );
        await tester.pumpAndSettle();
        expect(unsaved.hasUnwritten, isTrue);
        expect(isFlushed, isFalse);
        await tester.runAsync(() {
          gate.complete();
          return held;
        });
        expect(await custom(tester), [own, other]);
        expect(isFlushed, isTrue);
        expect(unsaved.hasUnwritten, isFalse);
      }, variant: mac);
    }

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      testWidgets('in ${locale.languageCode} at a zoom of 2.0 has all its '
          'words', (tester) async {
        final errors = await layoutErrorsDuring(
          () => openPalette(tester, locale: locale, zoom: 2),
        );
        expect(errors, isEmpty);
        expectStep<ColorPaletteSheet>();
        expect(textCuts(tester, popover), isEmpty);
      }, variant: mac);
    }
  });

  group('the repeat', () {
    testWidgets('a click outside keeps its end, picked in the step', (
      tester,
    ) async {
      final opened = await openRepeat(tester);
      await tap(tester, find.text('Ends').hitTestable());
      expectStep<CalendarDatePickerSheet>();
      await tap(tester, find.text('28').hitTestable());
      expect(find.byType(CalendarDatePickerSheet), findsNothing);
      await clickOutside(tester);
      expect(opened.answers, [
        weekly.copyWith(endDate: DateTime.utc(2026, 9, 28)),
      ]);
    }, variant: mac);

    testWidgets('a click outside drops a weekly one without a day, which has '
        'no Done', (tester) async {
      final opened = await openRepeat(tester);
      await tap(tester, find.bySemanticsLabel('Friday').hitTestable());
      expect(
        tester
            .widget<FormHeaderTextButton>(find.byType(FormHeaderTextButton))
            .onPressed,
        isNull,
      );
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(opened.answers, [null]);
    }, variant: mac);

    testWidgets('Escape drops it', (tester) async {
      final opened = await openRepeat(tester);
      await tap(tester, byId(SemanticsIds.repeatKind('daily')));
      await escape(tester);
      expect(opened.answers, [null]);
    }, variant: mac);
  });

  group('the filter', () {
    testWidgets('a click outside its check list keeps both', (tester) async {
      final opened = await openFilter(tester);
      await tap(tester, byId(SemanticsIds.filterPriority));
      expectStep<FilterCheckListSheet>();
      await tap(tester, byId(SemanticsIds.filterListRow('priority-1')));
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(opened.answers, [
        const CalendarGridFilters(priorities: {1}),
      ]);
    }, variant: mac);

    testWidgets('a click outside Only show keeps what was ticked there', (
      tester,
    ) async {
      final opened = await openFilter(tester);
      await tap(tester, byId(SemanticsIds.filterOnlyShow));
      expectStep<FilterCheckListSheet>();
      await tap(tester, find.byType(FormCheckRow).first);
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(opened.answers, [const CalendarGridFilters(trackedOnly: true)]);
    }, variant: mac);

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      testWidgets('in ${locale.languageCode} at a zoom of 2.0 it and its steps '
          'have all their words, but for two rows of one line', (tester) async {
        await tester.runAsync(
          () => presets.create(
            name: 'Tracked',
            filters: const CalendarGridFilters(trackedOnly: true),
          ),
        );
        await openFilter(tester, locale: locale, zoom: 2);
        // Two hold one line on purpose, on the phone too: a name of the
        // person's own can stand in their place, and the row keeps its height.
        final l10n = lookupAppLocalizations(locale);
        final oneLine = {l10n.filterPresetNone, l10n.filterPresetUpdateSaved};
        expect(textCuts(tester, popover, except: oneLine), isEmpty);
        for (final step in [
          SemanticsIds.filterSavedFilter,
          SemanticsIds.filterCategories,
          SemanticsIds.filterPriority,
          SemanticsIds.filterOnlyShow,
        ]) {
          await tap(tester, byId(step));
          expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
          expect(textCuts(tester, popover), isEmpty, reason: step);
          await escape(tester);
          expect(find.byType(CalendarFilterSheet), findsOneWidget);
        }
      }, variant: mac);
    }

    testWidgets('a click outside its categories keeps both', (tester) async {
      final opened = await openFilter(tester);
      await tap(tester, byId(SemanticsIds.filterCategories));
      expectStep<CategoryPickerSheet>();
      await tap(tester, byId(SemanticsIds.categoryPickRow('gym')));
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(opened.answers, [
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
      ]);
    }, variant: mac);

    testWidgets('a category made among them and unticked is hidden by a click '
        'outside, as by Done', (tester) async {
      await tester.runAsync(() => CategoryService.forTesting(db));
      addTearDown(CategoryService.reset);
      final opened = await openFilter(tester);
      await tap(tester, byId(SemanticsIds.filterCategories));
      await tap(tester, byId(SemanticsIds.categoryPickCreate));
      final editor = CategoryEditorRobot(tester);
      await editor.typeName('Dentist');
      await editor.save();
      final made = CalendarCategories.all.singleWhere(
        (category) => category.name == 'Dentist',
      );
      await tap(tester, byId(SemanticsIds.categoryPickRow(made.id)));
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(opened.answers.single?.hiddenCategoryIds, {made.id});
    }, variant: mac);

    testWidgets('a saved one picked in the step is a draft that a click '
        'outside keeps', (tester) async {
      const tracked = CalendarGridFilters(trackedOnly: true);
      late String id;
      await tester.runAsync(
        () async =>
            id = (await presets.create(name: 'Tracked', filters: tracked))!.id,
      );
      final opened = await openFilter(tester);
      await tap(tester, byId(SemanticsIds.filterSavedFilter));
      expectStep<FilterPresetSheet>();
      await tap(tester, byId(SemanticsIds.filterPresetRow(id)));
      expect(find.byType(CalendarFilterSheet), findsOneWidget);
      expect(opened.answers, isEmpty);
      await clickOutside(tester);
      expect(opened.answers, [tracked]);
    }, variant: mac);

    testWidgets('Escape drops the step, and then the filter', (tester) async {
      final opened = await openFilter(tester);
      await tap(tester, byId(SemanticsIds.filterPriority));
      await tap(tester, byId(SemanticsIds.filterListRow('priority-1')));
      await escape(tester);
      expect(find.byType(FilterCheckListSheet), findsNothing);
      expect(opened.answers, isEmpty);
      await clickOutside(tester);
      expect(opened.answers, [null], reason: 'nothing was chosen');
    }, variant: mac);

    testWidgets('its steps with the keys alone', (tester) async {
      final opened = await openFilter(tester);
      Future<void> tabTo(Finder row) async {
        bool isThere() {
          final context = FocusManager.instance.primaryFocus?.context;
          return context != null &&
              find
                  .descendant(
                    of: row,
                    matching: find.byElementPredicate((e) => e == context),
                  )
                  .evaluate()
                  .isNotEmpty;
        }

        for (var i = 0; i < 40 && !isThere(); i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
        }
        expect(isThere(), isTrue);
      }

      await tabTo(find.widgetWithText(FormPickerRow, 'Priority'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expectStep<FilterCheckListSheet>();
      await tabTo(find.byType(FormCheckRow).first);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      for (var step = 0; step < 2; step++) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.pumpAndSettle();
      }
      expect(popover, findsNothing);
      expect(opened.answers.single!.priorities, hasLength(1));
    }, variant: mac);

    for (final locale in const [Locale('de'), Locale('ro')]) {
      for (final isDark in [false, true]) {
        testWidgets('at 700 x 480 in ${locale.languageCode}, '
            '${isDark ? 'dark' : 'light'}, at a zoom of 2.0 it and its step '
            'stand in the window', (tester) async {
          final errors = await layoutErrorsDuring(() async {
            await openFilter(tester, locale: locale, zoom: 2, isDark: isDark);
            expectInside(tester);
            await tap(tester, byId(SemanticsIds.filterCategories));
            expectInside(tester);
          });
          expect(errors, isEmpty);
        }, variant: smallMac);
      }
    }
  });

  group('a live search keeps the height the window had', () {
    /// Types until nothing but the search is left, and takes it out again.
    Future<void> search(WidgetTester tester, Finder field) async {
      final before = tester.getRect(popover);
      await tester.enterText(field, 'no such thing');
      await tester.pumpAndSettle();
      expect(tester.getRect(popover), before);
      await tester.enterText(field, '');
      await tester.pumpAndSettle();
      expect(tester.getRect(popover), before);
    }

    void useCategories() => CalendarCategories.updateCache([
      for (var i = 0; i <= AppConstants.listSearchThreshold; i++)
        CalendarCategory(
          id: 'c$i',
          name: 'Kind $i',
          colorValue: 0xFF43A047,
          iconKey: 'work',
          sortOrder: i,
          isBuiltIn: false,
        ),
    ]);

    testWidgets('but a panel of them is as tall as what is left', (
      tester,
    ) async {
      useCategories();
      await open(
        tester,
        (context, _) =>
            CategoryPickerSheet.pickSingle(context, selectedId: 'c0'),
      );
      final before = tester.getSize(panel).height;
      await tester.enterText(find.byType(TextField), 'no such thing');
      await tester.pumpAndSettle();
      expect(tester.getSize(panel).height, lessThan(before));
    }, variant: mac);

    testWidgets('of the categories', (tester) async {
      useCategories();
      await open(
        tester,
        (context, anchor) => CategoryPickerSheet.pickSingle(
          context,
          anchor: anchor,
          selectedId: 'c0',
        ),
      );
      await search(tester, find.byType(TextField));
    }, variant: mac);

    testWidgets('of the saved filters', (tester) async {
      await tester.runAsync(() async {
        for (var i = 0; i <= AppConstants.listSearchThreshold; i++) {
          await presets.create(
            name: 'Filter $i',
            filters: CalendarGridFilters(priorities: {i % 5 + 1}),
          );
        }
      });
      await open(
        tester,
        (context, anchor) => FilterPresetSheet.show(
          context,
          anchor: anchor,
          current: CalendarGridFilters.none,
        ),
      );
      await search(tester, find.byType(TextField));
    }, variant: mac);
  });

  group('a template', () {
    late MarkdownBarBloc bar;

    setUp(() async {
      EventTemplateService.reset();
      await EventTemplateService.forTesting(db);
      bar = MarkdownBarBloc(barService: await MarkdownBarService.getInstance());
    });

    tearDown(() async {
      await bar.close();
      EventTemplateService.reset();
    });

    Future<void> openTemplate(WidgetTester tester) => open(
      tester,
      (context, _) => EventTemplateEditorSheet.show(
        context,
        draft: const EventTemplate(
          id: '',
          name: 'Push day',
          categoryId: 'gym',
          rule: OneTimeRecurrence(),
          time: EventTime(startMinute: 540),
        ),
      ),
    );

    testWidgets('is a panel as tall as its rows', (tester) async {
      tester.view.physicalSize = const Size(1280, 1400);
      await openTemplate(tester);
      final place = tester.getRect(panel);
      final group = tester.getRect(find.byType(FormRowGroup).last);
      expect(
        place.bottom - group.bottom,
        lessThanOrEqualTo(2 * FormMetrics.bodyBottom),
      );
      // In a lower window it stops there, and its rows scroll.
      tester.view.physicalSize = const Size(700, 480);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(panel).height,
        480 - ShellMetrics.panelWindowMargin,
      );
    }, variant: mac);

    testWidgets('each row has its window beside the panel, and two steps of '
        'the look go into the form', (tester) async {
      await openTemplate(tester);
      for (final (id, window) in [
        (SemanticsIds.templateCategory, CategoryPickerSheet),
        (SemanticsIds.templateStarts, TimePadSheet),
        (SemanticsIds.templateEnds, TimePadSheet),
        (SemanticsIds.templateRepeat, EventRepeatSheet),
      ]) {
        await tap(tester, byId(id));
        expect(
          find.descendant(of: popover, matching: find.byType(window)),
          findsOneWidget,
          reason: id,
        );
        expect(panel, findsOneWidget);
        await escape(tester);
      }

      await tap(tester, byId(SemanticsIds.templateLook));
      await pickIcon(tester);
      await pickColor(tester);
      await clickOutside(tester);
      expect(popover, findsNothing);
      expect(panel, findsOneWidget);
      final look = tester.widget<FormPickerRow>(
        find.byWidgetPredicate(
          (w) =>
              w is FormPickerRow && w.identifier == SemanticsIds.templateLook,
        ),
      );
      expect(look.value, 'Custom');
      expect((look.valueLeading! as FormValueDot).color.toARGB32(), palettes);
      // And the first Tab from there does not start over at the ✕.
      expect(
        find.descendant(
          of: find.byWidget(look),
          matching: find.byElementPredicate(
            (e) => e == FocusManager.instance.primaryFocus?.context,
          ),
        ),
        findsOneWidget,
      );
    }, variant: mac);
  });

  /// The list with one category of a partner's, whose row reads Family.
  Future<void> openShared(WidgetTester tester) async {
    const audience = ShareAudience(
      id: 'pair-1',
      displayName: 'Maria',
      members: [],
    );
    final service = FakeShareService(availability: const ShareReady(audience))
      ..shareOverview = const ShareOverview(
        partnerCategories: [
          PartnerSharedCategory(
            category: CalendarCategory(
              id: 'p-family',
              name: 'Family',
              colorValue: 0xFF3949AB,
              iconKey: 'work',
              sortOrder: 0,
              isBuiltIn: false,
              fromPartner: true,
            ),
            joinsMine: false,
            shown: true,
            eventCount: 18,
          ),
        ],
      );
    final bloc = ShareBloc(
      service: () async => service,
      calendarChanges: const Stream.empty(),
    );
    addTearDown(bloc.close);
    bloc.add(const ShareOpened());
    await tester.runAsync(
      () => bloc.stream.firstWhere((state) => state is ShareLoaded),
    );
    await open(
      tester,
      (context, _) => SharedCategoriesSheet.show(
        context,
        bloc: bloc,
        partner: const PartnerLook(name: 'Maria'),
      ),
    );
  }

  testWidgets("a partner's category stands beside its row in the panel of the "
      'list, which stays', (tester) async {
    await openShared(tester);
    expect(panel, findsOneWidget);
    await tap(tester, find.text('Family'));
    expect(panel, findsOneWidget);
    expect(
      find.descendant(of: popover, matching: find.byIcon(Icons.close_rounded)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: popover, matching: find.byType(SharedCategorySheet)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: popover,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.namesRoute == true &&
              w.properties.label == 'Category',
        ),
      ),
      findsOneWidget,
    );
    await escape(tester);
    expect(popover, findsNothing);
    expect(find.byType(SharedCategoriesSheet), findsOneWidget);
  }, variant: mac);

  group('on the phone', () {
    void usePhone(WidgetTester tester) {
      addTearDown(tester.view.reset);
      tester.view
        ..physicalSize = const Size(412, 915)
        ..devicePixelRatio = 1;
    }

    for (final (name, show, labels)
        in <(String, Future<void> Function(WidgetTester), List<String>)>[
          (
            'the filter',
            (tester) async {
              await tester.runAsync(
                () => presets.create(
                  name: 'Tracked',
                  filters: const CalendarGridFilters(trackedOnly: true),
                ),
              );
              await openFilter(tester);
            },
            ['Saved filter', 'Categories', 'Priority', 'Only show'],
          ),
          ('the repeat', openRepeat, ['Ends']),
          ("the partner's categories", openShared, ['Family']),
        ]) {
      testWidgets('the keys of $name come back to the row they opened', (
        tester,
      ) async {
        usePhone(tester);
        await show(tester);
        for (final label in labels) {
          final sheet = tester.widgetList(find.byType(BottomSheet)).length;
          final row = find.descendant(
            of: find.byType(FormPickerRow),
            matching: find.text(label),
          );
          await tester.ensureVisible(row.hitTestable());
          final node = Focus.of(tester.element(row.hitTestable()))
            ..requestFocus();
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.byType(BottomSheet), findsNWidgets(sheet + 1));
          expect(node.hasPrimaryFocus, isFalse);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(BottomSheet), findsNWidgets(sheet));
          expect(node.hasPrimaryFocus, isTrue, reason: label);
        }
      });
    }

    for (final (name, show, touch, done)
        in <
          (
            String,
            Future<Object?> Function(BuildContext, BuildContext),
            Finder,
            String,
          )
        >[
          (
            'the look',
            (context, anchor) => EventLookSheet.show(
              context,
              anchor: anchor,
              draft: const EventLookDraft(),
              category: CalendarCategories.resolve('gym'),
            ),
            find.byType(ColorSwatchDot).at(3),
            SemanticsIds.lookDone,
          ),
          (
            'the repeat',
            (context, anchor) => EventRepeatSheet.show(
              context,
              anchor: anchor,
              draft: weekly,
              startDate: DateTime.utc(2026, 9, 25),
              appearance: const CalendarAppearance(),
            ),
            find.text('Daily'),
            SemanticsIds.repeatDone,
          ),
          (
            'the filter',
            (context, anchor) => CalendarFilterSheet.show(
              context,
              anchor: anchor,
              filters: CalendarGridFilters.none,
            ),
            carrier(SemanticsIds.filterHolidays),
            SemanticsIds.filterApply,
          ),
        ]) {
      testWidgets('$name is a bottom sheet with an anchor too, and a tap '
          'above it drops what was chosen', (tester) async {
        usePhone(tester);
        final opened = await open(tester, show);
        expect(popover, findsNothing);
        expect(find.byType(BottomSheet), findsOneWidget);
        await tap(tester, touch);
        await tester.tapAt(const Offset(380, 10));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        expect(opened.answers, [null]);

        await tap(tester, find.text('open'));
        await tap(tester, byId(done));
        await tap(tester, find.text('open'));
        await tap(tester, touch);
        await tap(tester, byId(done));
        expect(opened.answers, hasLength(3));
        expect(opened.answers[1], isNotNull);
        expect(opened.answers[2], isNot(opened.answers[1]));
      });
    }
  });
}

/// What the sheets a row opened answered, in their order.
class _Opened<T> {
  final List<T?> answers = [];
}
