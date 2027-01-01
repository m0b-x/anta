import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/pages/calendar_settings_page.dart';
import 'package:anta/pages/markdown_colors_page.dart';
import 'package:anta/pages/markdown_settings_page.dart';
import 'package:anta/pages/shortcut_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/sync/sync_cadence.dart';
import 'package:anta/services/sync/sync_status.dart';
import 'package:anta/widgets/color_picker_sheet.dart';
import 'package:anta/widgets/sync_settings_sections.dart';

import '../support/mac_layout_variant.dart';

/// A string that names a tap has a form of its own on the Mac (G28 of
/// `docs/macos-settings.md`): each reader shows that one there, the phone's on
/// the phone, and never both.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('en'));

  late Directory tempDir;
  late MarkdownBarBloc barBloc;
  late CounterBloc counterBloc;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_mac_words');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    // Opened in real async: inside `testWidgets` the database answers on a
    // background isolate that `FakeAsync` never lets run.
    final db = await AppDatabase.getInstance();
    await db.customSelect('SELECT 1').get();
    await SettingsService.getInstance();
    await CalendarEventService.getInstance();
    await PublicHolidayService.getInstance();
    barBloc = MarkdownBarBloc(
      barService: await MarkdownBarService.getInstance(),
    );
    counterBloc = CounterBloc(
      counterService: await CounterService.getInstance(),
    );
  });

  tearDownAll(() async {
    await barBloc.close();
    await counterBloc.close();
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Shows [page], in a view tall enough that all of it is built.
  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    required bool onMac,
  }) async {
    if (onMac) {
      useMacLayout(tester, surface: const Size(700, 4000));
    } else {
      tester.view.physicalSize = const Size(412, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<MarkdownBarBloc>.value(value: barBloc),
          BlocProvider<CounterBloc>.value(value: counterBloc),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          navigatorObservers: [AppNavigator.routeObserver],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: page,
        ),
      ),
    );
    await settle(tester);
  }

  for (final onMac in [false, true]) {
    final where = onMac ? 'on the Mac' : 'on the phone';

    void reads({required String phone, required String mac}) {
      expect(find.text(onMac ? mac : phone), findsOneWidget);
      expect(find.text(onMac ? phone : mac), findsNothing);
    }

    testWidgets('the shortcuts, when there are none, $where', (tester) async {
      await pump(
        tester,
        const MarkdownSettingsPage(allShortcuts: []),
        onMac: onMac,
      );
      reads(phone: l10n.tapToAddShortcut, mac: l10n.tapToAddShortcutMac);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets("a shortcut's icon and its counters' tokens, $where", (
      tester,
    ) async {
      await pump(
        tester,
        ShortcutEditorPage(
          shortcut: const CustomMarkdownShortcut(
            id: 'sets',
            label: 'Sets',
            iconCodePoint: 0xe145,
            iconFontFamily: 'MaterialIcons',
            beforeText: '{c1}',
            afterText: '',
            insertType: 'counter',
            counters: [CounterBinding(counterId: 'sets')],
          ),
          onSave: (_) {},
        ),
        onMac: onMac,
      );
      reads(phone: l10n.tapToChangeIcon, mac: l10n.tapToChangeIconMac);
      reads(phone: l10n.counterTokensHint, mac: l10n.counterTokensHintMac);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the text colors, with none added, $where', (tester) async {
      await pump(tester, const MarkdownColorsPage(), onMac: onMac);
      reads(phone: l10n.markdownColorsEmpty, mac: l10n.markdownColorsEmptyMac);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the color a picker was opened on, $where', (tester) async {
      await pump(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  ColorPickerSheet.show(context, initialColor: 0xFF3A7BDE),
              child: const Text('open'),
            ),
          ),
        ),
        onMac: onMac,
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(
        find.byTooltip(l10n.colorPickerCurrentMac),
        onMac ? findsOneWidget : findsNothing,
      );
      expect(
        find.byTooltip(l10n.colorPickerCurrent),
        onMac ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the switch for a date picked outside the month, $where', (
      tester,
    ) async {
      await pump(tester, const CalendarSettingsPage(), onMac: onMac);
      reads(
        phone: l10n.calendarWheelSetsDate,
        mac: l10n.calendarWheelSetsDateMac,
      );
      reads(
        phone: l10n.calendarWheelSetsDateDesc,
        mac: l10n.calendarWheelSetsDateDescMac,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    // The line, and the template that keeps its height: the two have to agree.
    testWidgets('sync by hand with nothing to do, $where', (tester) async {
      await pump(tester, const Scaffold(), onMac: onMac);
      final context = tester.element(find.byType(Scaffold));
      final shown = onMac ? l10n.syncManualIdleMac : l10n.syncManualIdle;
      final other = onMac ? l10n.syncManualIdle : l10n.syncManualIdleMac;

      final (line, _, _) = syncStatusLine(
        context,
        l10n,
        SyncStatus(
          cadence: SyncCadence.manual,
          lastPullAt: DateTime(2026, 11, 9),
        ),
      );
      expect(line, shown);
      final templates = syncStatusLineTemplates(context, l10n);
      expect(templates, contains(shown));
      expect(templates, isNot(contains(other)));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
