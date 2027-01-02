import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/services/filter_preset_service.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/window_guidelines.dart';

/// The Calendar's filters as the Mac has them: a small window of 320. What each
/// of its rows does is `category_filter_sheets_test.dart`'s.
void main() {
  late AppDatabase db;
  late FilterPresetService service;

  setUpAll(loadGoldenFonts);

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    FilterPresetService.reset();
    db = await openTestDatabase();
    service = await FilterPresetService.forTesting(db);
  });

  tearDown(() async {
    FilterPresetService.reset();
    await db.close();
  });

  Finder byId(String id) => find.bySemanticsIdentifier(id);
  late final popover = byId(SemanticsIds.popover);
  late final none = byId(SemanticsIds.filterSavedChipNone);
  Finder chipOf(Finder id) =>
      find.ancestor(of: id, matching: find.byType(FormChip));

  /// The drawn edge of a chip, which its target goes beyond.
  Rect bodyOf(WidgetTester tester, Finder id) => tester.getRect(
    find.descendant(of: chipOf(id), matching: find.byType(Material)),
  );

  /// Whether all of the text in [of] is drawn.
  bool isWhole(WidgetTester tester, Finder of) => !tester
      .renderObject<RenderParagraph>(
        find.descendant(of: of, matching: find.byType(RichText)).last,
      )
      .didExceedMaxLines;

  Future<void> save(List<String> names) async {
    for (final (index, name) in names.indexed) {
      await service.create(
        name: name,
        filters: CalendarGridFilters(
          priorities: {index % 5 + 1},
          missedOnly: index > 4,
        ),
      );
    }
  }

  Future<void> open(
    WidgetTester tester, {
    CalendarGridFilters filters = CalendarGridFilters.none,
    int chipRows = 2,
    Locale locale = const Locale('en'),
    double zoom = 1,
    bool dark = false,
  }) async {
    final theme = dark ? AppTheme.dark() : AppTheme.light();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(zoom)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: FormPickerRow(
                label: 'open',
                onOpen: (anchor) => CalendarFilterSheet.show(
                  anchor,
                  anchor: anchor,
                  filters: filters,
                  chipRows: chipRows,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(tester.getSize(popover).width, ShellMetrics.popoverWidth);
  }

  group('the saved filters\' chips', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final chipRows in const [1, 2]) {
        testWidgets('have "No filter" whole at 2.0 in ${locale.languageCode}, '
            'and a name on half a row, in $chipRows rows', (tester) async {
          useMacLayout(tester);
          await save([
            'Every training session that I missed in the last long season',
            'Work',
            'Another name that no half of a row has the room for',
          ]);
          await open(tester, locale: locale, zoom: 2, chipRows: chipRows);
          expect(tester.takeException(), isNull);
          final row = tester.getRect(find.byType(FormChipRow));
          expect(isWhole(tester, chipOf(none)), isTrue);
          expect(bodyOf(tester, none).right, lessThan(row.right));
          final name = byId(SemanticsIds.filterSavedChip(0));
          expect(isWhole(tester, chipOf(name)), isFalse);
          expect(
            bodyOf(tester, name).width,
            lessThan((row.width - FormMetrics.chipSpacing) / 2),
          );
          // What the row reserved is what its chips take.
          expect(tester.getRect(chipOf(name)).bottom, lessThan(row.bottom));
          expect(
            tester.getRect(byId(SemanticsIds.filterSavedFilter)).top,
            greaterThanOrEqualTo(row.bottom),
          );
        });
      }
    }

    testWidgets('stand clear of the group\'s edge and of the divider, as of '
        'one another', (tester) async {
      useMacLayout(tester);
      await save([
        'Every training session that I missed',
        'Everything that is planned for work',
        'Another long name that no half has',
      ]);
      await open(tester);
      final row = tester.getRect(find.byType(FormChipRow));
      final first = bodyOf(tester, none);
      final second = bodyOf(tester, byId(SemanticsIds.filterSavedChip(1)));
      expect(first.height, FormMetrics.chipHeight);
      expect(first.top - row.top, 8);
      expect(second.top - first.bottom, 8);
      expect(row.bottom - second.bottom, 8);
    });
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('"Update saved filter" is whole at 2.0 in '
        '${locale.languageCode}, and one line with a name in it', (
      tester,
    ) async {
      useMacLayout(tester);
      const long =
          'Every training session that I missed in the last long season';
      await save([long]);
      await open(tester, locale: locale, zoom: 2);
      final update = find.byWidgetPredicate(
        (w) =>
            w is FormActionRow &&
            w.identifier == SemanticsIds.filterUpdateSaved,
      );
      expect(isWhole(tester, update), isTrue);

      final name = byId(SemanticsIds.filterSavedChip(0));
      await tester.ensureVisible(name);
      await tester.tap(name, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(tester.widget<FormActionRow>(update).label, contains(long));
      expect(isWhole(tester, update), isFalse);
      expect(
        tester.getSize(update).height,
        lessThan(2 * 2 * FormMetrics.labelLineHeight),
      );
    });
  }

  for (final dark in [false, true]) {
    for (final zoom in const [1.0, 2.0]) {
      testWidgets('meets the guidelines at $zoom, ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        useMacLayout(tester);
        await save(['Work', 'Training']);
        await open(tester, dark: dark, zoom: zoom);
        await expectMeetsGuidelines(tester);
      });
    }
  }
}
