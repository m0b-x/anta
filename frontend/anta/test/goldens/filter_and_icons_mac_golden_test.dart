@Tags(['golden'])
library;

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/services/filter_preset_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/second_click.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/icon_picker_sheet.dart';

import '../database/support/db_test_support.dart';
import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The Calendar's filters and the icon picker as the Mac has them, each a small
/// window beside the row that asked for it: as they open, and at the largest
/// zoom in the language whose words are the first to be cut.
void main() {
  late AppDatabase db;

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    FilterPresetService.reset();
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    final presets = await FilterPresetService.forTesting(db);
    for (final (index, name) in const ['Work', 'Training'].indexed) {
      await presets.create(
        name: name,
        filters: CalendarGridFilters(priorities: {index + 1}),
      );
    }
  });

  tearDown(() async {
    FilterPresetService.reset();
    SettingsService.reset();
    await db.close();
  });

  const plain = GoldenCell(
    dark: false,
    locale: Locale('en'),
    textScale: 1.0,
    size: Size(1280, 800),
    platform: TargetPlatform.macOS,
  );
  const zoomed = GoldenCell(
    dark: false,
    locale: Locale('ro'),
    textScale: 2.0,
    size: Size(1280, 800),
    platform: TargetPlatform.macOS,
  );

  /// The row, pressed, and the picture of what it opens.
  Future<void> draw(
    WidgetTester tester,
    String surface,
    GoldenCell cell,
    Future<void> Function(BuildContext anchor) onOpen,
  ) async {
    setGoldenSurface(tester, cell);
    // As the app hears its clicks: after one the window shows no focus line.
    SecondClick.instance.listen();
    addTearDown(SecondClick.instance.stopListening);
    final errors = await layoutErrorsDuring(() async {
      await tester.pumpWidget(
        goldenApp(
          cell,
          home: Builder(
            builder: (context) => Scaffold(
              backgroundColor: Theme.of(context).colorScheme.pageGround,
              body: Center(
                child: SizedBox(
                  width: 400,
                  child: FormRowGroup(
                    children: [FormPickerRow(label: 'ANTA', onOpen: onOpen)],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ANTA'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
    });
    expect(errors, isEmpty);
    await expectGolden(surface, cell);
  }

  for (final cell in const [plain, zoomed]) {
    testWidgets('filter on the Mac, ${cell.label}', (tester) async {
      await draw(
        tester,
        'filter_mac',
        cell,
        (anchor) => CalendarFilterSheet.show(
          anchor,
          anchor: anchor,
          filters: CalendarGridFilters.none,
        ),
      );
    });
  }

  testWidgets('icon picker on the Mac, ${zoomed.label}', (tester) async {
    await draw(
      tester,
      'icon_picker_mac',
      zoomed,
      (anchor) => IconPickerSheet.show(
        anchor,
        anchor: anchor,
        tint: Theme.of(anchor).colorScheme.primary,
        initialKey: 'event',
      ),
    );
  });
}
