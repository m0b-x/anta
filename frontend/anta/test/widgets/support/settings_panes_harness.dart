import 'dart:async';
import 'dart:io';

import 'package:anta/bloc/app_settings/app_settings_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/dev_options.dart';
import 'package:anta/models/settings_catalogue.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_palette_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_shell.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/support/db_test_support.dart';
import 'shell_harness.dart';

/// The Mac's Settings as ⌘, opens them, over the app's own pages and the
/// services those read.
class SettingsPanesHarness {
  late Directory _files;
  late AppDatabase _db;
  late ShellHarness shell;
  late AppSettingsBloc appSettings;

  /// Registers what every test of a suite needs; to be called in its `main`.
  void register() {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The app's own database, which the holiday service is bound to, beside
    // the in-memory one the settings live in.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

    setUpAll(() async {
      _files = await Directory.systemTemp.createTemp('anta_settings_panes');
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => _files.path,
          );
    });

    tearDownAll(() async {
      await AppDatabase.deleteAllData();
      try {
        await _files.delete(recursive: true);
      } catch (_) {}
    });

    setUp(() async {
      _reset();
      _db = await openTestDatabase();
      SettingsService.forTesting(_db);
      await CalendarEventService.forTesting(_db);
      await PublicHolidayService.getInstance();
      SettingsPanelRoute.forgetLastLeft();
      shell = ShellHarness();
      appSettings = AppSettingsBloc();
    });

    tearDown(() async {
      await appSettings.close();
      DevOptions.instance.lockDeveloperMode();
      _reset();
      await _db.close();
    });
  }

  static void _reset() {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarEventService.reset();
    PublicHolidayService.reset();
    CalendarPaletteService.reset();
  }

  TransitionBuilder builder({double textScale = 1}) =>
      (context, child) => BlocProvider<AppSettingsBloc>.value(
        value: appSettings,
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      );

  /// Mounts the app and opens Settings in it, with [row]'s page in the pane
  /// where one is named.
  Future<SettingsPanelRoute> open(
    WidgetTester tester, {
    SettingsHubRow? row,
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) async {
    await shell.pump(
      tester,
      surface: surface,
      locale: locale,
      builder: builder(textScale: textScale),
    );
    return openOver(tester, row: row);
  }

  /// [open] over an app that is mounted already.
  Future<SettingsPanelRoute> openOver(
    WidgetTester tester, {
    SettingsHubRow? row,
  }) async {
    unawaited(
      AppNavigator.toSettingsHub(AppNavigator.navigatorKey.currentContext!),
    );
    await settle(tester);
    final route = shell.routes.pushed.whereType<SettingsPanelRoute>().last;
    if (row != null) await pick(tester, row);
    return route;
  }

  /// Builds the app again in the language and the theme that were chosen, as
  /// `main.dart` does.
  Future<void> followSettings(WidgetTester tester) async {
    final AppSettingsState(:localeCode, :themeMode) = appSettings.state;
    await shell.remount(
      tester,
      tester.widget<AppShell>(find.byType(AppShell)),
      theme: themeMode == ThemeMode.dark ? AppTheme.dark() : AppTheme.light(),
      locale: Locale(localeCode ?? 'en'),
      builder: builder(),
    );
    await settle(tester);
  }

  Finder rowOf(SettingsHubRow row) =>
      find.bySemanticsIdentifier(row.identifier);

  Finder get field => find.descendant(
    of: find.bySemanticsIdentifier(SemanticsIds.settingsHubSearch),
    matching: find.byType(EditableText),
    matchRoot: true,
  );

  Future<void> pick(WidgetTester tester, SettingsHubRow row) async {
    await tester.ensureVisible(rowOf(row));
    await tester.tap(rowOf(row));
    await settle(tester);
  }

  Future<void> search(WidgetTester tester, String words) async {
    await tester.enterText(field, words);
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await settle(tester);
  }

  /// The pages read a database, which answers in real time alone.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
      if (i > 5 && find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        return;
      }
    }
  }

  /// Which row's page the pane shows, at its first level.
  static SettingsHubRow? shownIn(SettingsPanelRoute route) => SettingsHubRow
      .values
      .where((row) => row.pane?.isSamePlaceAs(route.pages.section) ?? false)
      .firstOrNull;

  static int depthOf(SettingsPanelRoute route) =>
      route.pages.stackOf(ShellColumn.detail).length;
}
